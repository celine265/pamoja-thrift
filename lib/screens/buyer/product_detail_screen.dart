import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/product_model.dart';
import '../../models/cart_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/chat_service.dart';
import '../../services/seller_service.dart';
import '../../services/user_service.dart';
import '../../utils/constants.dart';
import '../../theme/app_theme.dart';
import '../../widgets/product_image_widgets.dart';
import 'buyer_main_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final ProductModel product;

  const ProductDetailScreen({super.key, required this.product});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  String? _selectedSize;

  String _formatPriceKsh(double price) => 'KSh ${NumberFormat('#,##0').format(price)}';

  void _addToCart() {
    if (_selectedSize == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a size')),
      );
      return;
    }

    final cartProvider = context.read<CartProvider>();
    cartProvider.addItem(CartItem(
      productId: widget.product.id,
      name: widget.product.name,
      price: widget.product.price,
      costPrice: widget.product.costPrice,
      imageUrl: widget.product.primaryImageUrl,
      selectedSize: _selectedSize!,
      sellerId: widget.product.sellerId,
    ));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${widget.product.name} added to cart!'), duration: const Duration(seconds: 2)),
    );

    Navigator.pop(context);
  }

  void _contactSeller() async {
    final authProvider = context.read<AuthProvider>();
    final currentUser = authProvider.user;
    
    if (currentUser == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please sign in to contact the seller')),
        );
      }
      return;
    }

    try {
      final sellerService = SellerService();
      final seller = await sellerService.getSellerProfile(widget.product.sellerId);
      final sellerName = seller?.name ?? seller?.shopName ?? 'Seller';

      final userService = UserService();
      final buyerProfile = await userService.getUser(currentUser.uid);
      final buyerName = buyerProfile?.name ?? currentUser.displayName ?? 'Buyer';

      final chatService = ChatService();
      final conversation = await chatService.getOrCreateConversation(
        buyerId: currentUser.uid,
        buyerName: buyerName,
        sellerId: widget.product.sellerId,
        sellerName: sellerName,
        productId: widget.product.id,
        productName: widget.product.name,
      );

      if (conversation != null && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BuyerMainScreen(
              initialTabIndex: 2,
              conversationId: conversation.conversationId,
              otherUserId: widget.product.sellerId,
              otherUserName: sellerName,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 350,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: ImageCarousel(
                imageUrls: widget.product.imageUrls,
                height: 350,
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.share),
                onPressed: () {},
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Chip(label: Text(widget.product.category), backgroundColor: AppColors.primary.withValues(alpha: 0.1)),
                      const SizedBox(width: 8),
                      Chip(label: Text('Stock: ${widget.product.stock}'), backgroundColor: Colors.orange.withValues(alpha: 0.1)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(widget.product.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(_formatPriceKsh(widget.product.price), style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 16),
                  const Text('Select Size', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: widget.product.sizes.map((size) {
                      final isSelected = _selectedSize == size;
                      return ChoiceChip(
                        label: Text(size),
                        selected: isSelected,
                        onSelected: (_) => setState(() => _selectedSize = size),
                        selectedColor: AppColors.primary.withValues(alpha: 0.3),
                        labelStyle: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  if (widget.product.description != null && widget.product.description!.isNotEmpty) ...[
                    const Divider(),
                    const SizedBox(height: 16),
                    const Text('Description', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 8),
                    Text(widget.product.description!, style: TextStyle(color: Colors.grey[700], height: 1.5)),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _contactSeller,
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Contact Seller'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8, offset: const Offset(0, -2))],
        ),
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _addToCart,
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Add to Cart'),
            ),
          ),
        ),
      ),
    );
  }
}
