import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../providers/cart_provider.dart';
import '../models/cart_model.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../services/order_service.dart';
import '../providers/auth_provider.dart';
import '../services/seller_service.dart';
import '../services/product_service.dart';
import '../utils/constants.dart';
import 'signup_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({Key? key}) : super(key: key);

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final ProductService _productService = ProductService();
  final Map<String, bool> _favouriteStatus = {};

  Future<void> _toggleFavourite(String productId, String sellerId) async {
    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.user?.uid;
    if (userId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please login to add favourites')),
        );
      }
      return;
    }

    final isFavourited = _favouriteStatus[productId] ?? false;
    
    if (isFavourited) {
      await _productService.removeFromFavourites(productId, userId);
    } else {
      final product = await _productService.getProduct(productId);
      if (product != null) {
        await _productService.addToFavourites(productId, userId);
      }
    }

    setState(() {
      _favouriteStatus[productId] = !isFavourited;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isFavourited ? 'Removed from favourites' : 'Added to favourites'),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _loadFavouriteStatus(List<CartItem> items) async {
    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.user?.uid;
    if (userId == null) return;

    for (final item in items) {
      final isFav = await _productService.isFavourited(item.productId, userId);
      if (mounted) {
        setState(() {
          _favouriteStatus[item.productId] = isFav;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cartProvider = context.read<CartProvider>();
      if (cartProvider.items.isNotEmpty) {
        _loadFavouriteStatus(cartProvider.items);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final items = cartProvider.items;
    const exchangeRate = AppConstants.exchangeRate;

    return Scaffold(
      appBar: AppBar(title: const Text('Shopping Cart')),
      body: items.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('Your cart is empty', style: TextStyle(fontSize: 18, color: Colors.grey[600])),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Continue Shopping'),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return Dismissible(
                        key: Key(item.productId + item.selectedSize),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => cartProvider.removeItem(index),
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          color: Colors.red,
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        child: Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: item.imageUrl,
                                    width: 80,
                                    height: 80,
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      width: 80,
                                      height: 80,
                                      color: Colors.grey[200],
                                      child: const Center(child: CircularProgressIndicator()),
                                    ),
                                    errorWidget: (context, url, error) => Container(
                                      width: 80,
                                      height: 80,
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
                                      Text(item.name, style: Theme.of(context).textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 4),
                                      Text('Size: ${item.selectedSize}', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                      const SizedBox(height: 4),
                                      Text(
                                        'KSh ${(item.price * exchangeRate).toStringAsFixed(0)}',
                                        style: TextStyle(
                                          color: Theme.of(context).colorScheme.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        '\$${item.price.toStringAsFixed(2)}',
                                        style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        _favouriteStatus[item.productId] == true
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        color: _favouriteStatus[item.productId] == true ? Colors.red : Colors.grey,
                                      ),
                                      onPressed: () => _toggleFavourite(item.productId, item.sellerId ?? ''),
                                      tooltip: 'Add to favourites',
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline),
                                      onPressed: () => cartProvider.updateQuantity(index, -1),
                                    ),
                                    Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline),
                                      onPressed: () => cartProvider.updateQuantity(index, 1),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  onPressed: () => cartProvider.removeItem(index),
                                  tooltip: 'Remove item',
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total (${cartProvider.itemCount} items)',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'KSh ${(cartProvider.total * exchangeRate).toStringAsFixed(0)}',
                                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                        color: Theme.of(context).colorScheme.primary,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                Text(
                                  '\$${cartProvider.total.toStringAsFixed(2)}',
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () => _checkout(context, cartProvider),
                            child: const Text('Proceed to Checkout'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _checkout(BuildContext context, CartProvider cartProvider) async {
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.user;
    if (user == null) {
      Navigator.pop(context);
      authProvider.setSelectedRole(UserRole.buyer);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const SignupScreen()),
      );
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final orderService = OrderService();
      final sellerService = SellerService();

      for (final item in cartProvider.items) {
        String sellerName = 'Unknown Seller';
        try {
          final sellerNameData = await sellerService.getSellerName(item.sellerId ?? '');
          if (sellerNameData != null) sellerName = sellerNameData;
        } catch (_) {}

        final order = OrderModel(
          orderId: '',
          buyerId: user.uid,
          buyerName: user.displayName ?? user.email ?? 'Buyer',
          buyerPhone: '',
          buyerEmail: user.email ?? '',
          sellerId: item.sellerId ?? '',
          sellerName: sellerName,
          productId: item.productId,
          productName: item.name,
          productImage: item.imageUrl,
          quantity: item.quantity,
          size: item.selectedSize,
          totalPrice: item.price * item.quantity,
          status: OrderStatus.pending,
          createdAt: DateTime.now(),
        );

        await orderService.createOrder(order);
      }

      cartProvider.clearCart();
      Navigator.pop(context);

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Colors.green, size: 64),
          title: const Text('Order Placed!'),
          content: const Text('Your order has been placed successfully. The seller will contact you soon.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Checkout failed: $e')));
    }
  }
}
