import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/order_service.dart';
import '../../providers/auth_provider.dart';
import '../../models/order_model.dart';
import '../../theme/app_theme.dart';
import 'package:intl/intl.dart';

class SellerOrdersTab extends StatefulWidget {
  const SellerOrdersTab({super.key});

  @override
  State<SellerOrdersTab> createState() => _SellerOrdersTabState();
}

class _SellerOrdersTabState extends State<SellerOrdersTab> {
  final OrderService _orderService = OrderService();
  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String _timeFilter = 'all';

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    final authProvider = context.read<AuthProvider>();
    final sellerId = authProvider.user?.uid;
    if (sellerId == null) return;

    try {
      final orders = await _orderService.getSellerOrders(sellerId);
      setState(() {
        _orders = orders;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  List<OrderModel> _getFilteredOrders() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(Duration(days: now.weekday - 1));
    final monthStart = DateTime(now.year, now.month, 1);

    switch (_timeFilter) {
      case 'today':
        return _orders.where((o) => o.createdAt.isAfter(todayStart)).toList();
      case 'week':
        return _orders.where((o) => o.createdAt.isAfter(weekStart)).toList();
      case 'month':
        return _orders.where((o) => o.createdAt.isAfter(monthStart)).toList();
      default:
        return _orders;
    }
  }

  void _updateStatus(OrderModel order, OrderStatus newStatus) async {
    try {
      await _orderService.updateOrderStatus(order.orderId, newStatus);
      _loadOrders();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Order status updated to ${newStatus.name}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to update status: $e')));
      }
    }
  }

  void _contactBuyer(String phone, String name) async {
    final Uri whatsappUri = Uri.parse('https://wa.me/?text=Hi $name, regarding your order on Pamoja Thrift');
    if (await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    }
  }

  void _callBuyer(String phone) async {
    final Uri telUri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(telUri)) {
      await launchUrl(telUri);
    }
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.confirmed:
        return Colors.blue;
      case OrderStatus.delivered:
        return Colors.green;
      case OrderStatus.cancelled:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredOrders = _getFilteredOrders();
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shopping_bag_outlined, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text('No orders yet', style: TextStyle(fontSize: 18, color: Colors.grey[600])),
                      const SizedBox(height: 8),
                      Text('Customer orders will appear here', style: TextStyle(color: Colors.grey[500])),
                    ],
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Row(
                        children: [
                          Text('Orders', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                          const Spacer(),
                          Text('${filteredOrders.length} orders', style: TextStyle(color: Colors.grey[600])),
                        ],
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          _buildTimeFilterChip('All Orders', 'all'),
                          const SizedBox(width: 8),
                          _buildTimeFilterChip('Today', 'today'),
                          const SizedBox(width: 8),
                          _buildTimeFilterChip('This Week', 'week'),
                          const SizedBox(width: 8),
                          _buildTimeFilterChip('This Month', 'month'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _loadOrders,
                        child: filteredOrders.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.inbox_outlined, size: 64, color: Colors.grey[400]),
                                    const SizedBox(height: 16),
                                    Text('No orders for this period', style: TextStyle(fontSize: 16, color: Colors.grey[600])),
                                  ],
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: filteredOrders.length,
                                itemBuilder: (context, index) {
                                  final order = filteredOrders[index];
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              ClipRRect(
                                                borderRadius: BorderRadius.circular(8),
                                                child: Image.network(
                                                  order.productImage,
                                                  width: 60,
                                                  height: 60,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => Container(
                                                    width: 60,
                                                    height: 60,
                                                    color: Colors.grey[200],
                                                    child: const Icon(Icons.image_not_supported, color: Colors.grey),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(order.productName, style: const TextStyle(fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
                                                    const SizedBox(height: 4),
                                                    Text('Size: ${order.size} | Qty: ${order.quantity}', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                                    Text('KSh ${order.totalPrice.toStringAsFixed(0)}', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)),
                                                  ],
                                                ),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: _getStatusColor(order.status).withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                                child: Text(order.statusDisplay, style: TextStyle(color: _getStatusColor(order.status), fontWeight: FontWeight.bold, fontSize: 12)),
                                              ),
                                            ],
                                          ),
                                          const Divider(height: 20),
                                          Row(
                                            children: [
                                              const Icon(Icons.person_outline, size: 16, color: Colors.grey),
                                              const SizedBox(width: 4),
                                              Text(order.buyerName, style: const TextStyle(fontWeight: FontWeight.w500)),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Icon(Icons.phone_outlined, size: 16, color: Colors.grey),
                                              const SizedBox(width: 4),
                                              Text(order.buyerPhone.isNotEmpty ? order.buyerPhone : 'No phone', style: TextStyle(color: Colors.grey[600])),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Icon(Icons.email_outlined, size: 16, color: Colors.grey),
                                              const SizedBox(width: 4),
                                              Text(order.buyerEmail, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text('Ordered: ${DateFormat('MMM d, yyyy HH:mm').format(order.createdAt)}', style: TextStyle(color: Colors.grey[500], fontSize: 11)),
                                          const SizedBox(height: 12),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  onPressed: () => _contactBuyer(order.buyerPhone, order.buyerName),
                                                  icon: const Icon(Icons.chat, size: 16),
                                                  label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                                                  style: OutlinedButton.styleFrom(foregroundColor: Colors.green, side: const BorderSide(color: Colors.green)),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  onPressed: () => _callBuyer(order.buyerPhone),
                                                  icon: const Icon(Icons.call, size: 16),
                                                  label: const Text('Call', style: TextStyle(fontSize: 12)),
                                                  style: OutlinedButton.styleFrom(foregroundColor: Colors.blue, side: const BorderSide(color: Colors.blue)),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          DropdownButtonFormField<OrderStatus>(
                                            initialValue: order.status,
                                            decoration: const InputDecoration(
                                              labelText: 'Update Status',
                                              border: OutlineInputBorder(),
                                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                            ),
                                            items: OrderStatus.values.map((status) {
                                              return DropdownMenuItem(value: status, child: Text(status.name.toUpperCase()));
                                            }).toList(),
                                            onChanged: (newStatus) {
                                              if (newStatus != null) {
                                                _updateStatus(order, newStatus);
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildTimeFilterChip(String label, String value) {
    final isSelected = _timeFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _timeFilter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.grey[200],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey[700],
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
