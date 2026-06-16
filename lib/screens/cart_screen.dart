import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/cart_provider.dart';
import '../models/cart_model.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';
import '../services/chat_service.dart';
import '../providers/auth_provider.dart';
import '../services/product_service.dart';
import '../services/notification_service.dart';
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
      appBar: AppBar(
        title: const Text('Shopping Cart'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () async {
              await NotificationService.showNotification(
                id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
                title: 'Test Notification',
                body: 'This is a test notification from the buyer!',
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Test notification sent!')));
              }
            },
          ),
        ],
      ),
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
                  onPlaceOrder: () => _placeOrder(context, cartProvider),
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
        content: Text('Remove "" from your cart?'),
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

  Future<void> _placeOrder(BuildContext context, CartProvider cartProvider) async {
    final firebaseUser = auth.FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please log in to place an order'), backgroundColor: Colors.red),
        );
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignupScreen()));
      }
      return;
    }

    if (cartProvider.items.isEmpty) return;

    try {
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(firebaseUser.uid).get();
      final userData = userDoc.data() ?? {};
      if (userData.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('User profile not found. Please complete your profile.'), backgroundColor: Colors.red),
          );
        }
        return;
      }

      final rawName = userData['name'] ?? firebaseUser.displayName ?? '';
      final buyerName = rawName.isNotEmpty && !rawName.contains('@') ? rawName : 'Buyer';
      final sellerId = cartProvider.items.first.sellerId;
      if (sellerId == null || sellerId.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Seller information is missing.'), backgroundColor: Colors.red),
          );
        }
        return;
      }

      final sellerDoc = await FirebaseFirestore.instance.collection('users').doc(sellerId).get();
      final sellerData = sellerDoc.data() ?? {};
      final sellerName = sellerData['name'] ?? sellerData['shopName'] ?? 'Seller';

      for (final item in cartProvider.items) {
        final order = OrderModel(
          orderId: '',
          buyerId: firebaseUser.uid,
          buyerName: buyerName,
          buyerPhone: userData['phone'] ?? '',
          buyerEmail: firebaseUser.email ?? '',
          buyerAddress: null,
          sellerId: item.sellerId ?? '',
          sellerName: sellerName,
          productId: item.productId,
          productName: item.name,
          productImage: item.imageUrl,
          quantity: item.quantity,
          size: item.selectedSize,
          totalPrice: item.total,
          costPrice: item.costPrice,
          status: OrderStatus.pending,
          createdAt: DateTime.now(),
        );

        final orderDocId = await _orderService.createOrder(order);

        await NotificationService.showOrderNotification(
          id: DateTime.now().millisecondsSinceEpoch.remainder(2147483647),
          title: 'New Order!',
          body: '$buyerName ordered ${item.name} x${item.quantity}',
          orderId: orderDocId,
        );
      }

      final chatService = ChatService();
      final firstItem = cartProvider.items.first;
      final conversation = await chatService.getOrCreateConversation(
        buyerId: firebaseUser.uid,
        buyerName: buyerName,
        sellerId: sellerId,
        sellerName: sellerName,
        productId: firstItem.productId,
        productName: firstItem.name,
      );

      await chatService.sendMessage(
        conversationId: conversation.conversationId,
        senderId: firebaseUser.uid,
        senderName: buyerName,
        text: 'Hi! I\'ve placed an order for ${firstItem.name}. Let\'s discuss payment and delivery.',
        buyerId: firebaseUser.uid,
        sellerId: sellerId,
        buyerName: buyerName,
        sellerName: sellerName,
      );

      cartProvider.clearCart();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => BuyerMainScreen(
            initialTabIndex: 2,
            conversationId: conversation.conversationId,
            otherUserId: sellerId,
            otherUserName: sellerName,
          ),
        ),
        (route) => false,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order placed successfully. Contact the seller through chat to arrange payment and delivery.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      print('Place Order Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Order failed: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}
