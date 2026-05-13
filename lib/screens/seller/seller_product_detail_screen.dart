import 'package:flutter/material.dart';
import '../../models/product_model.dart';
import '../../services/product_service.dart';
import '../../services/storage_service.dart';
import '../../utils/constants.dart';
import '../../theme/app_theme.dart';
import '../../widgets/product_image_widgets.dart';
import '../add_product_screen.dart';

class SellerProductDetailScreen extends StatefulWidget {
  final ProductModel product;

  const SellerProductDetailScreen({super.key, required this.product});

  @override
  State<SellerProductDetailScreen> createState() => _SellerProductDetailScreenState();
}

class _SellerProductDetailScreenState extends State<SellerProductDetailScreen> {
  final ProductService _productService = ProductService();
  final StorageService _storageService = StorageService();
  bool _isDeleting = false;

  Future<void> _editProduct() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddProductScreen(product: widget.product),
      ),
    );
    if (mounted) {
      Navigator.pop(context);
    }
  }

  Future<void> _deleteProduct() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Are you sure you want to delete "${widget.product.name}"? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isDeleting = true);

    try {
      // Delete product from Firestore
      await _productService.deleteProduct(widget.product.id);
      
      // Delete images from Firebase Storage
      await _storageService.deleteProductImages(widget.product.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product deleted successfully')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete product: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Product Details', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: _editProduct,
            tooltip: 'Edit Product',
          ),
          IconButton(
            icon: _isDeleting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.delete, color: Colors.red),
            onPressed: _isDeleting ? null : _deleteProduct,
            tooltip: 'Delete Product',
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Carousel
            ImageCarousel(
              imageUrls: product.imageUrls,
              height: 350,
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status badges
                  Row(
                    children: [
                      Chip(
                        label: Text(product.category, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                        backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        label: Text('Stock: ${product.stock}'),
                        backgroundColor: Colors.orange.withValues(alpha: 0.1),
                      ),
                      const SizedBox(width: 8),
                      if (product.isSold)
                        Chip(
                          label: const Text('SOLD'),
                          backgroundColor: Colors.red.withValues(alpha: 0.1),
                          labelStyle: const TextStyle(color: Colors.red),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Product name
                  Text(
                    product.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),

                  // Price
                  Text(
                    'KSh ${product.price.toStringAsFixed(0)}',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  Text(
                    '\$${(product.price / AppConstants.exchangeRate).toStringAsFixed(2)}',
                    style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 16),

                  const Divider(),
                  const SizedBox(height: 16),

                  // Sizes
                  const Text(
                    'Available Sizes',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: product.sizes.map((size) {
                      return Chip(label: Text(size, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)));
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Condition
                  Row(
                    children: [
                      const Text(
                        'Condition: ',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(product.condition),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Description
                  if (product.description != null && product.description!.isNotEmpty) ...[
                    const Divider(),
                    const SizedBox(height: 16),
                    const Text(
                      'Description',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      product.description!,
                      style: TextStyle(color: Colors.grey[700], height: 1.5),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Action buttons
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _editProduct,
                      icon: const Icon(Icons.edit),
                      label: const Text('Edit Product'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isDeleting ? null : _deleteProduct,
                      icon: const Icon(Icons.delete, color: Colors.red),
                      label: Text(
                        'Delete Product',
                        style: TextStyle(color: Colors.red[700]),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: BorderSide(color: Colors.red[700]!),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
