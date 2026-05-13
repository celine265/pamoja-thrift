import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';

enum TimeFilter { today, thisWeek, thisMonth, custom }

enum StatusFilter { all, completed, pending, cancelled }

class SellerDashboardProvider extends ChangeNotifier {
  final OrderService _orderService = OrderService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String? _error;

  TimeFilter _timeFilter = TimeFilter.today;
  StatusFilter _statusFilter = StatusFilter.all;
  StreamSubscription<List<OrderModel>>? _ordersSub;

  DateTime? _customStartDate;
  DateTime? _customEndDate;

  // ================= GETTERS =================

  List<OrderModel> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get error => _error;

  TimeFilter get timeFilter => _timeFilter;
  StatusFilter get statusFilter => _statusFilter;

  DateTime? get customStartDate => _customStartDate;
  DateTime? get customEndDate => _customEndDate;

  bool get isCustomDateRange => _customStartDate != null && _customEndDate != null;

  // ================= FILTERED DATA =================

  List<OrderModel> get filteredOrders => _applyFilters(_orders);

  int get totalOrders => filteredOrders.length;

  // ================= SALES BREAKDOWN BY PERIOD =================

  double get todaySales => _getSalesForPeriod(TimeFilter.today);
  double get weekSales => _getSalesForPeriod(TimeFilter.thisWeek);
  double get monthSales => _getSalesForPeriod(TimeFilter.thisMonth);

  double _getSalesForPeriod(TimeFilter filter) {
    final now = DateTime.now();
    final startOfPeriod = _getStartOfPeriod(now, filter);

    final periodOrders = _orders.where(
      (o) =>
          o.createdAt.isAfter(startOfPeriod) &&
          (o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered),
    );

    return periodOrders.fold(0.0, (total, o) => total + o.totalPrice);
  }

  // ================= SALES (Current Filter) =================

  double get totalSales {
    final validOrders = filteredOrders.where(
      (o) => o.status == OrderStatus.pending || o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered,
    );

    return validOrders.fold(0.0, (total, o) => total + o.totalPrice);
  }

  double get grossProfit {
    final validOrders = filteredOrders.where(
      (o) => o.status == OrderStatus.pending || o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered,
    );

    return validOrders.fold(0.0, (total, o) {
      final profit = o.totalPrice - (o.costPrice * o.quantity);
      return total + profit;
    });
  }

  double get costOfGoods {
    final validOrders = filteredOrders.where(
      (o) => o.status == OrderStatus.pending || o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered,
    );

    return validOrders.fold(0.0, (total, o) => total + (o.costPrice * o.quantity));
  }

  // ================= WALLET =================

  // Only DELIVERED orders can be withdrawn
  double get availableBalance {
    final delivered = _orders.where((o) => o.status == OrderStatus.delivered);

    return delivered.fold(0.0, (total, o) => total + o.totalPrice);
  }

  // Pending orders not yet cleared (includes confirmed/pending)
  double get pendingBalance {
    final pending = _orders.where((o) => o.status == OrderStatus.pending || o.status == OrderStatus.confirmed);

    return pending.fold(0.0, (total, o) => total + o.totalPrice);
  }

  // All-time earnings
  double get totalEarnings {
    final completed = _orders.where((o) => o.status == OrderStatus.delivered);

    return completed.fold(0.0, (total, o) => total + o.totalPrice);
  }

  // ================= TOP PRODUCTS =================

  @override
  void dispose() {
    _ordersSub?.cancel();
    super.dispose();
  }

  Map<String, int> get topSellingProducts {
    final completed = filteredOrders.where(
      (o) => o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered,
    );

    final Map<String, int> productCounts = {};

    for (final order in completed) {
      productCounts[order.productName] = (productCounts[order.productName] ?? 0) + order.quantity;
    }

    final sorted = productCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Map.fromEntries(sorted.take(5));
  }

  // ================= SALES TREND =================

  double get previousPeriodSales {
    final now = DateTime.now();
    final startOfCurrent = _getStartOfPeriod(now, _timeFilter);

    final Duration periodLength;
    switch (_timeFilter) {
      case TimeFilter.today:
        periodLength = const Duration(days: 1);
      case TimeFilter.thisWeek:
        periodLength = const Duration(days: 7);
      case TimeFilter.thisMonth:
        periodLength = const Duration(days: 30);
      case TimeFilter.custom:
        periodLength = const Duration(days: 1);
    }

    final startOfPrevious = startOfCurrent.subtract(periodLength);

    final previousOrders = _orders.where(
      (o) =>
          o.createdAt.isAfter(startOfPrevious) &&
          o.createdAt.isBefore(startOfCurrent) &&
          (o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered),
    );

    return previousOrders.fold(0.0, (total, o) => total + o.totalPrice);
  }

  String? get salesTrend {
    if (previousPeriodSales == 0) return null;

    final change = ((totalSales - previousPeriodSales) / previousPeriodSales) * 100;

    return '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)}%';
  }

  String? get customDateRangeLabel {
    if (!isCustomDateRange) return null;

    final start = _customStartDate!;
    final end = _customEndDate!;

    if (start == end) {
      return '${start.day}/${start.month}/${start.year}';
    }

    return '${start.day}/${start.month} - ${end.day}/${end.month}/${end.year}';
  }

  // ================= LOAD DATA =================

  Future<void> loadOrders(String sellerId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _orders = await _orderService.getSellerOrders(sellerId);
    } catch (e) {
      _error = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  void startListening(String sellerId) {
    _isLoading = true;
    notifyListeners();

    _ordersSub?.cancel();

    _ordersSub = _orderService
        .streamSellerOrders(sellerId)
        .listen(
          (orders) {
            _orders = orders;
            _isLoading = false;
            notifyListeners();
          },
          onError: (e) {
            _error = e.toString();
            _isLoading = false;
            notifyListeners();
          },
        );
  }

  // ================= FILTER CONTROLS =================

  void setTimeFilter(TimeFilter filter) {
    if (filter != TimeFilter.custom) {
      _customStartDate = null;
      _customEndDate = null;
    }
    _timeFilter = filter;
    notifyListeners();
  }

  void setStatusFilter(StatusFilter filter) {
    _statusFilter = filter;
    notifyListeners();
  }

  void setCustomDateRange(DateTime start, DateTime end) {
    _customStartDate = start;
    _customEndDate = end;
    _timeFilter = TimeFilter.custom;
    notifyListeners();
  }

  void clearCustomDateRange() {
    _customStartDate = null;
    _customEndDate = null;
    _timeFilter = TimeFilter.thisWeek;
    notifyListeners();
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus newStatus) async {
    try {
      await _orderService.updateOrderStatus(orderId, newStatus);
      final index = _orders.indexWhere((o) => o.orderId == orderId);
      if (index != -1) {
        final old = _orders[index];
        _orders[index] = OrderModel(
          orderId: old.orderId,
          buyerId: old.buyerId,
          buyerName: old.buyerName,
          buyerPhone: old.buyerPhone,
          buyerEmail: old.buyerEmail,
          buyerAddress: old.buyerAddress,
          sellerId: old.sellerId,
          sellerName: old.sellerName,
          productId: old.productId,
          productName: old.productName,
          productImage: old.productImage,
          quantity: old.quantity,
          size: old.size,
          totalPrice: old.totalPrice,
          costPrice: old.costPrice,
          status: newStatus,
          createdAt: old.createdAt,
        );
        notifyListeners();
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  // ================= FILTER LOGIC =================

  List<OrderModel> _applyFilters(List<OrderModel> orders) {
    final now = DateTime.now();
    DateTime startOfPeriod;

    if (isCustomDateRange) {
      startOfPeriod = _customStartDate!;
    } else {
      startOfPeriod = _getStartOfPeriod(now, _timeFilter);
    }

    var filtered = orders.where((o) => !o.createdAt.isBefore(startOfPeriod)).toList();

    if (isCustomDateRange && _customEndDate != null) {
      final endOfPeriod = DateTime(_customEndDate!.year, _customEndDate!.month, _customEndDate!.day, 23, 59, 59);

      filtered = filtered.where((o) => o.createdAt.isBefore(endOfPeriod)).toList();
    }

    if (_statusFilter != StatusFilter.all) {
      switch (_statusFilter) {
        case StatusFilter.completed:
          filtered = filtered
              .where((o) => o.status == OrderStatus.delivered)
              .toList();

        case StatusFilter.pending:
          filtered = filtered.where((o) => o.status == OrderStatus.pending).toList();

        case StatusFilter.cancelled:
          filtered = filtered.where((o) => o.status == OrderStatus.cancelled).toList();

        case StatusFilter.all:
          break;
      }
    }

    return filtered;
  }

  DateTime _getStartOfPeriod(DateTime now, TimeFilter filter) {
    switch (filter) {
      case TimeFilter.today:
        return DateTime(now.year, now.month, now.day);

      case TimeFilter.thisWeek:
        final daysFromMonday = now.weekday - 1;
        return DateTime(now.year, now.month, now.day - daysFromMonday);

      case TimeFilter.thisMonth:
        return DateTime(now.year, now.month, 1);

      case TimeFilter.custom:
        return _customStartDate ?? DateTime(now.year, now.month, now.day);
    }
  }
}
