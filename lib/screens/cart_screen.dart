import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../models/cart_model.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../services/order_service.dart';
import '../providers/auth_provider.dart';
import '../services/seller_service.dart';
import '../services/product_service.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../widgets/cart_item_card.dart';
import '../widgets/cart_summary.dart';
import '../widgets/empty_cart.dart';
import 'signup_screen.dart';
import 'buyer/product_detail_screen.dart';
import 'buyer/buyer_main_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final ProductService _productService = ProductService();
  final OrderService _orderService = OrderService();
  final SellerService _sellerService = SellerService();
  final Map<String, bool> _favouriteStatus = {};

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

  Future<void> _toggleFavourite(String productId, String sellerId) async {
    final authProvider = context.read<AuthProvider>();
    final userId = authProvider.user?.uid;
    if (userId == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please login to add favourites')));
      }
      return;
    }

    final isFavourited = _favouriteStatus[productId] ?? false;

    if (isFavourited) {
      await _productService.removeFromFavourites(productId, userId);
    } else {
      await _productService.addToFavourites(productId, userId);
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

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final items = cartProvider.items;

    return Scaffold(
      appBar: AppBar(title: const Text('Shopping Cart'), centerTitle: true),
      body: items.isEmpty
          ? EmptyCart(onContinueShopping: () => Navigator.pop(context))
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return CartItemCard(
                        item: item,
                        index: index,
                        isFavourited: _favouriteStatus[item.productId] ?? false,
                        onIncrement: () => cartProvider.updateQuantity(index, 1),
                        onDecrement: () => cartProvider.updateQuantity(index, -1),
                        onDelete: () => _confirmDelete(context, cartProvider, index, item),
                        onTap: () => _viewProduct(item),
                        onToggleFavourite: () => _toggleFavourite(item.productId, item.sellerId ?? ''),
                      );
                    },
                  ),
                ),
                CartSummary(
                  itemCount: cartProvider.itemCount,
                  total: cartProvider.total,
                  onCheckout: () => _checkout(context, cartProvider),
                ),
              ],
            ),
    );
  }

  void _viewProduct(CartItem item) async {
    final product = await _productService.getProduct(item.productId);
    if (product != null && mounted) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)));
    }
  }

  Future<void> _confirmDelete(BuildContext context, CartProvider cartProvider, int index, CartItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Item'),
        content: Text('Remove "${item.name}" from your cart?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      cartProvider.removeItem(index);
    }
  }

  Future<bool> _callMakePayment() async {
    try {
      final result = await FirebaseFunctions.instance.httpsCallable('makepayment').call();

      final data = result.data as Map<String, dynamic>?;

      print("FUNCTION RESPONSE: $data");

      if (mounted) {
        if (data != null && data['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Token received! Ready for payment.'), backgroundColor: Colors.green),
          );
        } else {
          final errorMsg = data?['error'] ?? 'Unknown error';

          print("FUNCTION ERROR RESPONSE: $errorMsg");

          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $errorMsg'), backgroundColor: Colors.red));
        }
      }

      return data?['success'] == true;
    } catch (e, stackTrace) {
      print("CATCH ERROR: $e");
      print("STACK TRACE: $stackTrace");

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }

      return false;
    }
  }

  Future<void> _checkout(BuildContext context, CartProvider cartProvider) async {
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.user;
    if (user == null) {
      authProvider.setSelectedRole(UserRole.buyer);
      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignupScreen()));
      }
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        content: Row(
          children: [const CircularProgressIndicator(), const SizedBox(width: 16), const Text('Processing...')],
        ),
      ),
    );

    final paymentSuccess = await _callMakePayment();
    if (!paymentSuccess) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment failed. Please try again.')));
      }
      return;
    }

    try {
      for (final item in cartProvider.items) {
        String sellerName = 'Unknown Seller';
        try {
          final sellerNameData = await _sellerService.getSellerName(item.sellerId ?? '');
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

        await _orderService.createOrder(order);
      }

      cartProvider.clearCart();
      if (mounted) {
        Navigator.pop(context);

        showDialog(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            icon: const Icon(Icons.check_circle, color: Colors.green, size: 64),
            title: const Text('Order Placed!'),
            content: const Text('Your order has been placed successfully. The seller will contact you soon.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  Navigator.pop(context);
                  // Use pushAndRemoveUntil to navigate to BuyerMainScreen
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const BuyerMainScreen()),
                    (route) => route.isFirst,
                  );
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Checkout failed: $e')));
      }
    }
  }
}
