import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:intl/intl.dart';
import '../providers/cart_provider.dart';
import '../models/cart_model.dart';
import '../models/order_model.dart';
import '../services/order_service.dart';
import '../providers/auth_provider.dart';
import '../services/product_service.dart';
import '../services/notification_service.dart';
import '../widgets/cart_item_card.dart';
import '../widgets/cart_summary.dart';
import '../widgets/empty_cart.dart';
import 'signup_screen.dart';
import 'order_confirmation_screen.dart';
import 'buyer/product_detail_screen.dart';
import 'buyer/buyer_main_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

enum PaymentStatus { success, pending, failed }

class _CartScreenState extends State<CartScreen> {
  final ProductService _productService = ProductService();
  final OrderService _orderService = OrderService();
  final Map<String, bool> _favouriteStatus = {};
  bool _isProcessingPayment = false;
  bool _orderCreated = false;
  String? _currentCheckoutId;
  StreamSubscription? _paymentSubscription;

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
  void dispose() {
    _paymentSubscription?.cancel();
    super.dispose();
  }

  void _closeAllDialogs() {
    if (!mounted) return;
    while (Navigator.canPop(context)) {
      Navigator.pop(context);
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

  String _formatPhoneNumber(String phone) {
    String cleaned = phone.replaceAll(RegExp(r'\D'), '');

    if (cleaned.startsWith('0')) {
      cleaned = '254${cleaned.substring(1)}';
    }

    return cleaned;
  }

  Future<Map<String, dynamic>?> _initiateStkPush(
    String phoneNumber,
    int amount,
    String checkoutId,
    List<Map<String, dynamic>> items,
    String customerEmail,
    String customerPhone,
    String deliveryAddress,
  ) async {
    try {
      final formattedPhone = _formatPhoneNumber(phoneNumber);
      final user = auth.FirebaseAuth.instance.currentUser;
      print('Initiating STK Push for phone: $formattedPhone, amount: $amount, checkoutId: $checkoutId');

      final result = await FirebaseFunctions.instance.httpsCallable('makepayment').call({
        'paymentMethod': 'mpesa',
        'phoneNumber': formattedPhone,
        'amount': amount,
        'checkoutId': checkoutId,
        'customerId': user?.uid,
        'customerEmail': customerEmail,
        'customerPhone': customerPhone,
        'deliveryAddress': deliveryAddress,
        'items': items,
      });

      print('STK Push response: ${result.data}');
      return result.data as Map<String, dynamic>?;
    } catch (e) {
      print('STK Push Exception: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<PaymentStatus> _waitForPayment(String checkoutRequestID, String checkoutId) async {
    if (!mounted) return PaymentStatus.failed;

    _showPaymentPendingDialog();

    final completer = Completer<PaymentStatus>();
    bool _isCompleted = false;

    _paymentSubscription?.cancel();

    _paymentSubscription = FirebaseFirestore.instance.collection('payment_status').doc(checkoutId).snapshots().listen((
      docSnapshot,
    ) async {
      if (_isCompleted || !mounted) return;

      final data = docSnapshot.data();
      if (data == null) return;

      final status = data['status'] as String?;

      if (status == 'SUCCESS') {
        _isCompleted = true;
        _closeAllDialogs();
        completer.complete(PaymentStatus.success);
      } else if (status == 'FAILED') {
        _isCompleted = true;
        _closeAllDialogs();
        completer.complete(PaymentStatus.failed);
      }
    });

    return completer.future.timeout(
      const Duration(minutes: 2),
      onTimeout: () {
        _isCompleted = true;
        _closeAllDialogs();
        return PaymentStatus.pending;
      },
    );
  }

  void _showPaymentPendingDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('M-Pesa Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            const Text('Check your phone to enter M-Pesa PIN'),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                _paymentSubscription?.cancel();
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkout(BuildContext context, CartProvider cartProvider) async {
    if (_isProcessingPayment) return;

    try {
      final firebaseUser = auth.FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please log in to complete payment'), backgroundColor: Colors.red),
          );
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignupScreen()));
        }
        return;
      }

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OrderConfirmationScreen(
            onConfirmOrder: (paymentMethod) {
              if (paymentMethod == 'mpesa') {
                _processMpesaPayment(context, cartProvider);
              } else {
                _processCodOrder(context, cartProvider);
              }
            },
          ),
        ),
      );
    } catch (e) {
      print('Checkout Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Checkout Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _processMpesaPayment(BuildContext context, CartProvider cartProvider) async {
    if (_isProcessingPayment) return;
    _isProcessingPayment = true;
    _orderCreated = false;

    final phoneController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Enter M-Pesa Phone Number'),
        content: TextField(
          controller: phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: ' 0797616664'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Continue')),
        ],
      ),
    );

    if (confirmed != true || phoneController.text.isEmpty) {
      _isProcessingPayment = false;
      return;
    }

    String phoneNumber = phoneController.text.replaceAll(' ', '').replaceAll('-', '');
    if (phoneNumber.startsWith('+254')) {
      phoneNumber = phoneNumber.substring(1);
    } else if (phoneNumber.startsWith('0')) {
      phoneNumber = '254${phoneNumber.substring(1)}';
    } else if (phoneNumber.startsWith('7') || phoneNumber.startsWith('1')) {
      phoneNumber = '254$phoneNumber';
    }

    final user = auth.FirebaseAuth.instance.currentUser;
    final checkoutId = 'CHK-${DateTime.now().millisecondsSinceEpoch}-${user?.uid.substring(0, 6) ?? 'unknown'}';
    _currentCheckoutId = checkoutId;

    final items = cartProvider.items.map((item) => item.toJson()).toList();
    final customerEmail = user?.email ?? '';
    final customerPhone = phoneNumber;
    final deliveryAddress = '';

    try {
      final result = await _initiateStkPush(
        phoneNumber,
        cartProvider.total.toInt(),
        checkoutId,
        items,
        customerEmail,
        customerPhone,
        deliveryAddress,
      );

      if (!mounted) {
        _isProcessingPayment = false;
        return;
      }

      if (result == null || result['success'] != true) {
        final errorMsg = result?['error'] ?? 'Unknown error';
        _isProcessingPayment = false;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('STK Push failed: $errorMsg'), backgroundColor: Colors.red));
        return;
      }

      final checkoutRequestID = result['CheckoutRequestID'] as String?;
      if (checkoutRequestID == null) {
        _isProcessingPayment = false;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('No checkout request ID received'), backgroundColor: Colors.red));
        return;
      }

      final paymentStatus = await _waitForPayment(checkoutRequestID, _currentCheckoutId!);

      if (paymentStatus == PaymentStatus.success) {
        if (!mounted) return;
        _closeAllDialogs();

        await NotificationService.showPaymentNotification(
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title: 'Payment Successful!',
          body: 'KES ${NumberFormat('#,##0').format(cartProvider.total.toInt())} has been paid successfully.',
          orderId: _currentCheckoutId,
        );

        await showDialog(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Payment Successful'),
            content: Text('KES ${NumberFormat('#,##0').format(cartProvider.total.toInt())} has been paid successfully.'),
            actions: [ElevatedButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
          ),
        );
        await _createOrders(context, cartProvider);
      } else if (paymentStatus == PaymentStatus.pending) {
        if (!mounted) return;
        _showPendingPaymentDialog(cartProvider);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Payment failed or cancelled'), backgroundColor: Colors.red));
      }
    } catch (e) {
      print('M-PESA ERROR: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Payment Error: $e'), backgroundColor: Colors.red));
      }
    } finally {
      _isProcessingPayment = false;
    }
  }

  Future<void> _showPendingPaymentDialog(CartProvider cartProvider) async {
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.hourglass_empty, color: Colors.orange, size: 48),
        title: const Text('Payment May Be Processing'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('No payment confirmation received yet.', textAlign: TextAlign.center),
            SizedBox(height: 8),
            Text(
              'If you already paid, your payment may still be processing. Check your M-Pesa SMS for confirmation.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'retry'), child: const Text('Check Again')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'failed'), child: const Text('Payment Failed')),
        ],
      ),
    );

    if (result == 'retry') {
      if (_currentCheckoutId == null) return;

      final docSnapshot = await FirebaseFirestore.instance.collection('payment_status').doc(_currentCheckoutId).get();

      if (docSnapshot.exists) {
        final status = docSnapshot.data()?['status'] as String?;

        if (status == 'SUCCESS') {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Payment confirmed! Processing order...'), backgroundColor: Colors.green),
          );
          await _createOrders(context, cartProvider);
        } else if (status == 'FAILED') {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Payment failed. Please try again.'), backgroundColor: Colors.red),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Payment still pending. Check your phone for M-Pesa confirmation.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment record not found. Please try again.'), backgroundColor: Colors.red),
        );
      }
    } else if (result == 'failed') {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Payment failed. Please try again.'), backgroundColor: Colors.red));
    }
  }

  Future<void> _processCodOrder(BuildContext context, CartProvider cartProvider) async {
    try {
      _orderCreated = false;
      await _createOrders(context, cartProvider);
    } catch (e) {
      print('COD ORDER ERROR: $e');
      _orderCreated = false;
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Order Error: ${e.toString()}'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _createOrders(BuildContext context, CartProvider cartProvider) async {
    if (_orderCreated) return;
    _orderCreated = true;
    _isProcessingPayment = false;

    final authProvider = context.read<AuthProvider>();

    if (authProvider.user == null) {
      throw Exception('User not logged in');
    }

    final userDoc = await FirebaseFirestore.instance.collection('users').doc(authProvider.user!.uid).get();
    final userData = userDoc.data() ?? {};

    if (userData.isEmpty) {
      throw Exception('User profile not found. Please complete your profile.');
    }

    final parts = <String>[];
    if (userData['streetAddress'] != null && userData['streetAddress'].toString().isNotEmpty) {
      parts.add(userData['streetAddress'].toString());
    }
    if (userData['city'] != null && userData['city'].toString().isNotEmpty) {
      parts.add(userData['city'].toString());
    }
    if (userData['postalCode'] != null && userData['postalCode'].toString().isNotEmpty) {
      parts.add(userData['postalCode'].toString());
    }
    if (userData['landmark'] != null && userData['landmark'].toString().isNotEmpty) {
      parts.add(userData['landmark'].toString());
    }
    final buyerAddress = parts.isNotEmpty ? parts.join(', ') : null;

    for (final item in cartProvider.items) {
      final order = OrderModel(
        orderId: '',
        buyerId: authProvider.user!.uid,
        buyerName: userData['name'] ?? '',
        buyerPhone: userData['phone'] ?? '',
        buyerEmail: authProvider.user!.email ?? '',
        buyerAddress: buyerAddress,
        sellerId: item.sellerId ?? '',
        sellerName: '',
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
        body: 'You have a new order for ${item.name}',
        orderId: orderDocId,
      );
    }

    if (!mounted) return;

    cartProvider.clearCart();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const BuyerMainScreen(initialTabIndex: 0)),
      (route) => false,
    );

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Order placed successfully!'), backgroundColor: Colors.green));
  }
}
