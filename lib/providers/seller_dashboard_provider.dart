import 'package:flutter/foundation.dart';
import '../../models/order_model.dart';
import '../../services/order_service.dart';

enum TimeFilter { today, thisWeek, thisMonth }

enum StatusFilter { all, completed, pending, cancelled }

class SellerDashboardProvider extends ChangeNotifier {
  final OrderService _orderService = OrderService();

  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String? _error;

  TimeFilter _timeFilter = TimeFilter.thisWeek;
  StatusFilter _statusFilter = StatusFilter.all;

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

  // ================= SALES =================

  double get totalSales {
    final completed = filteredOrders.where(
      (o) => o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered,
    );

    return completed.fold(0.0, (sum, o) => sum + o.totalPrice);
  }

  double get netProfit {
    final completed = filteredOrders.where(
      (o) => o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered,
    );

    return completed.fold(0.0, (sum, o) => sum + (o.totalPrice * 0.9));
  }

  // ================= WALLET =================

  // Only DELIVERED orders can be withdrawn
  double get availableBalance {
    final delivered = filteredOrders.where((o) => o.status == OrderStatus.delivered);

    return delivered.fold(0.0, (sum, o) => sum + (o.totalPrice * 0.9));
  }

  // Pending orders not yet cleared
  double get pendingBalance {
    final pending = filteredOrders.where((o) => o.status == OrderStatus.pending);

    return pending.fold(0.0, (sum, o) => sum + o.totalPrice);
  }

  // ================= TOP PRODUCTS =================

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
        break;
      case TimeFilter.thisWeek:
        periodLength = const Duration(days: 7);
        break;
      case TimeFilter.thisMonth:
        periodLength = const Duration(days: 30);
        break;
    }

    final startOfPrevious = startOfCurrent.subtract(periodLength);

    final previousOrders = _orders.where(
      (o) =>
          o.createdAt.isAfter(startOfPrevious) &&
          o.createdAt.isBefore(startOfCurrent) &&
          (o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered),
    );

    return previousOrders.fold(0.0, (sum, o) => sum + o.totalPrice);
  }

  String? get salesTrend {
    if (previousPeriodSales == 0) return null;

    final change = ((totalSales - previousPeriodSales) / previousPeriodSales) * 100;

    return '${change >= 0 ? '+' : ''}${change.toStringAsFixed(0)}%';
  }

  String? get customDateRangeLabel => null;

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

  // ================= FILTER CONTROLS =================

  void setTimeFilter(TimeFilter filter) {
    _timeFilter = filter;
    _customStartDate = null;
    _customEndDate = null;
    notifyListeners();
  }

  void setStatusFilter(StatusFilter filter) {
    _statusFilter = filter;
    notifyListeners();
  }

  void setCustomDateRange(DateTime start, DateTime end) {
    _customStartDate = start;
    _customEndDate = end;
    notifyListeners();
  }

  void clearCustomDateRange() {
    _customStartDate = null;
    _customEndDate = null;
    notifyListeners();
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

    var filtered = orders.where((o) => o.createdAt.isAfter(startOfPeriod)).toList();

    if (isCustomDateRange && _customEndDate != null) {
      final endOfPeriod = DateTime(_customEndDate!.year, _customEndDate!.month, _customEndDate!.day, 23, 59, 59);

      filtered = filtered.where((o) => o.createdAt.isBefore(endOfPeriod)).toList();
    }

    if (_statusFilter != StatusFilter.all) {
      switch (_statusFilter) {
        case StatusFilter.completed:
          filtered = filtered
              .where((o) => o.status == OrderStatus.confirmed || o.status == OrderStatus.delivered)
              .toList();
          break;

        case StatusFilter.pending:
          filtered = filtered.where((o) => o.status == OrderStatus.pending).toList();
          break;

        case StatusFilter.cancelled:
          filtered = filtered.where((o) => o.status == OrderStatus.cancelled).toList();
          break;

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
        return now.subtract(Duration(days: now.weekday - 1));

      case TimeFilter.thisMonth:
        return DateTime(now.year, now.month, 1);
    }
  }
}
