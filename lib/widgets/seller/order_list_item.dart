import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/order_model.dart';
import '../../theme/app_theme.dart';

class OrderListItem extends StatelessWidget {
  final OrderModel order;
  final VoidCallback? onTap;
  final Function(OrderStatus)? onStatusUpdate;

  const OrderListItem({
    super.key,
    required this.order,
    this.onTap,
    this.onStatusUpdate,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        if (onTap != null) {
          onTap!();
        }
      },
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            _buildProductImage(),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.productName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        'x${order.quantity}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      _buildStatusBadge(),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _formatKES(order.totalPrice),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDate(order.createdAt),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                _buildMoreMenu(context),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImage() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: order.productImage.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: order.productImage,
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              placeholder: (_, __) => _buildPlaceholder(),
              errorWidget: (_, __, ___) => _buildPlaceholder(),
            )
          : _buildPlaceholder(),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: 56,
      height: 56,
      color: AppColors.shimmerBase,
      child: const Icon(
        Icons.image_not_supported,
        color: AppColors.textSecondary,
        size: 24,
      ),
    );
  }

  Widget _buildStatusBadge() {
    final statusInfo = _getStatusInfo(order.status);
    
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: statusInfo.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        statusInfo.label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: statusInfo.color,
        ),
      ),
    );
  }

  ({String label, Color color}) _getStatusInfo(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return (label: 'Pending', color: AppColors.warning);
      case OrderStatus.confirmed:
        return (label: 'Confirmed', color: AppColors.accent);
      case OrderStatus.delivered:
        return (label: 'Delivered', color: AppColors.success);
      case OrderStatus.cancelled:
        return (label: 'Cancelled', color: AppColors.error);
    }
  }

  String _formatKES(double amount) {
    return 'KSh ${amount.toStringAsFixed(0)}';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) {
      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');
      return '$hour:$minute';
    } else if (diff.inDays == 1) {
      return 'Yesterday';
    } else if (diff.inDays < 7) {
      return '${diff.inDays}d ago';
    } else {
      return '${date.day}/${date.month}';
    }
  }

  Widget _buildMoreMenu(BuildContext context) {
    return GestureDetector(
      onTap: () => _showStatusMenu(context),
      child: const Icon(
        Icons.more_vert,
        size: 20,
        color: AppColors.textSecondary,
      ),
    );
  }

  void _showStatusMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Update Order Status',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            if (order.status != OrderStatus.delivered)
              ListTile(
                leading: const Icon(Icons.check_circle, color: AppColors.success),
                title: const Text('Mark as Delivered'),
                onTap: () {
                  Navigator.pop(context);
                  _updateStatus(context, OrderStatus.delivered);
                },
              ),
            if (order.status != OrderStatus.cancelled)
              ListTile(
                leading: const Icon(Icons.cancel, color: AppColors.error),
                title: const Text('Cancelled by Buyer'),
                onTap: () {
                  Navigator.pop(context);
                  _updateStatus(context, OrderStatus.cancelled);
                },
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _updateStatus(BuildContext context, OrderStatus newStatus) async {
    if (onStatusUpdate != null) {
      onStatusUpdate!(newStatus);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Order marked as ${newStatus.name}'),
        backgroundColor: AppColors.primary,
      ),
    );
  }

  void _showOrderDetails(BuildContext context) {
    final statusInfo = _getStatusInfo(order.status);
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Order Details',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                _buildDetailRow('Order ID', order.orderId),
                _buildDetailRow('Product', order.productName),
                _buildDetailRow('Quantity', 'x${order.quantity}'),
                _buildDetailRow('Size', order.size),
                _buildDetailRow('Total Price', 'KSh ${order.totalPrice.toStringAsFixed(0)}'),
                if (order.costPrice > 0)
                  _buildDetailRow('Cost Price', 'KSh ${order.costPrice.toStringAsFixed(0)}'),
                if (order.costPrice > 0)
                  _buildDetailRow('Profit', 'KSh ${(order.totalPrice - (order.costPrice * order.quantity)).toStringAsFixed(0)}', valueColor: AppColors.success),
                _buildDetailRow('Status', statusInfo.label, valueColor: statusInfo.color),
                _buildDetailRow('Date', _formatFullDate(order.createdAt)),
                const Divider(height: 30),
                Text(
                  'Buyer Information',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _buildDetailRow('Name', order.buyerName),
                _buildDetailRow('Phone', order.buyerPhone),
                _buildDetailRow('Email', order.buyerEmail),
                if (order.buyerAddress != null && order.buyerAddress!.isNotEmpty)
                  _buildDetailRow('Address', order.buyerAddress!),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatFullDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${date.day} ${months[date.month - 1]} ${date.year} at ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
