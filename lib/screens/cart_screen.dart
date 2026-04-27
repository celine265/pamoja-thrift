import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../providers/cart_provider.dart';
import '../models/cart_model.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../services/order_service.dart';
import '../providers/auth_provider.dart';
import '../services/seller_service.dart';
import '../services/product_service.dart';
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

enum PaymentStatus { success, pending, failed }

class _CartScreenState extends State<CartScreen> {
  final ProductService _productService = ProductService();
  final OrderService _orderService = OrderService();
  final SellerService _sellerService = SellerService();
  final Map<String, bool> _favouriteStatus = {};
  bool _isProcessingPayment = false;
  bool _isCancelled = false;
  String? _currentCheckoutRequestID;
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

  String formatPhoneNumber(String phone) {
    String cleaned = phone.replaceAll(RegExp(r'\D'), '');

    if (cleaned.startsWith('0')) {
      cleaned = '254${cleaned.substring(1)}';
    }

    return cleaned;
  }

  Future<String?> _showPhoneNumberDialog() async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Phone Number'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: '0797616664', labelText: 'M-Pesa Phone Number'),
          maxLength: 10,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              final phone = controller.text.trim();
              if (phone.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter phone number')));
                return;
              }

              Navigator.pop(context, phone);
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  // ✅ FIXED FUNCTION - Using HTTP instead of Firebase Callable
  Future<Map<String, dynamic>?> _callStkPush(String phoneNumber, int amount) async {
    try {
      final formattedPhone = formatPhoneNumber(phoneNumber);
      print('Calling stkPush with phone: $formattedPhone, amount: $amount');

      final url = Uri.parse('https://us-central1-pamoja--thrift.cloudfunctions.net/initiateStkPush');
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phoneNumber': formattedPhone, 'amount': amount}),
      );

      print('STK Push raw response: ${response.body}');
      print('STK Push status code: ${response.statusCode}');

      if (response.statusCode != 200) {
        return {'success': false, 'error': 'HTTP Error: ${response.statusCode}'};
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      print('STK Push Response: $data');

      return data;
    } catch (e) {
      print('🔥 STK Push Exception: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<PaymentStatus> _waitForPaymentCallback(
    String? checkoutRequestID, {
    int maxWaitSeconds = 60,
    bool Function()? isCancelledFn,
  }) async {
    print('Waiting for payment callback for checkoutRequestID: $checkoutRequestID');
    final db = FirebaseFirestore.instance;
    final startTime = DateTime.now();

    while (DateTime.now().difference(startTime).inSeconds < maxWaitSeconds) {
      if (isCancelledFn != null && isCancelledFn()) {
        print('Payment polling cancelled by user');
        return PaymentStatus.failed;
      }

      await Future.delayed(const Duration(seconds: 2));

      if (isCancelledFn != null && isCancelledFn()) {
        print('Payment polling cancelled by user');
        return PaymentStatus.failed;
      }

      if (checkoutRequestID != null) {
        final snapshot = await db
            .collection('mpesa_transactions')
            .where('checkoutRequestID', isEqualTo: checkoutRequestID)
            .limit(1)
            .get();

        if (snapshot.docs.isNotEmpty) {
          final payment = snapshot.docs.first.data();
          final resultCode = payment['resultCode'] as int?;
          print('Payment callback found: $payment');
          if (isCancelledFn != null && isCancelledFn()) {
            print('Payment confirmed but user cancelled - ignoring');
            return PaymentStatus.failed;
          }
          return resultCode == 0 ? PaymentStatus.success : PaymentStatus.failed;
        }
      }
    }

    print('Payment timeout - no callback received, marking as pending');
    return PaymentStatus.pending;
  }

  Future<PaymentStatus> _checkPaymentStatus(String? checkoutRequestID) async {
    if (checkoutRequestID == null) return PaymentStatus.failed;
    final db = FirebaseFirestore.instance;
    final snapshot = await db
        .collection('mpesa_transactions')
        .where('checkoutRequestID', isEqualTo: checkoutRequestID)
        .limit(1)
        .get();

    if (snapshot.docs.isNotEmpty) {
      final payment = snapshot.docs.first.data();
      final resultCode = payment['resultCode'] as int?;
      print('Re-check payment: $payment');
      return resultCode == 0 ? PaymentStatus.success : PaymentStatus.failed;
    }
    return PaymentStatus.pending;
  }

  void _listenToPayment(String checkoutRequestID) {
    _paymentSubscription?.cancel(); // cancel old listener if any

    _paymentSubscription = FirebaseFirestore.instance
        .collection('mpesa_transactions')
        .where('checkoutRequestID', isEqualTo: checkoutRequestID)
        .limit(1)
        .snapshots()
        .listen((snapshot) {
          if (!mounted) return;

          if (snapshot.docs.isEmpty) return;

          final data = snapshot.docs.first.data();
          final resultCode = data['resultCode'];

          if (resultCode == 0) {
            _closeAllDialogs();

            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Payment successful 🎉'), backgroundColor: Colors.green));

            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const BuyerMainScreen()));
          } else {
            _closeAllDialogs();

            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Payment failed'), backgroundColor: Colors.red));
          }
        });
  }

  Future<PaymentStatus> _callMakePayment() async {
    final cartProvider = context.read<CartProvider>();
    final totalAmount = cartProvider.total.toInt();

    _isCancelled = false;
    _isProcessingPayment = true;
    _currentCheckoutRequestID = null;

    final phone = await _showPhoneNumberDialog();
    if (phone == null) {
      _isProcessingPayment = false;
      return PaymentStatus.failed;
    }

    if (!mounted) {
      _isProcessingPayment = false;
      return PaymentStatus.failed;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        content: Row(
          children: [const CircularProgressIndicator(), const SizedBox(width: 16), const Text('Sending STK Push...')],
        ),
      ),
    );

    try {
      final result = await _callStkPush(phone, totalAmount);

      if (!mounted) {
        _isProcessingPayment = false;
        return PaymentStatus.failed;
      }

      if (result != null && result['success'] == true) {
        _currentCheckoutRequestID = result['checkoutRequestID'] as String?;
        print('STK Push SUCCESS - CheckoutRequestID: $_currentCheckoutRequestID');

        Navigator.pop(context);

        if (!mounted) {
          _isProcessingPayment = false;
          return PaymentStatus.failed;
        }

        _isCancelled = false;
        final waitDialogContext = context;

        showDialog(
          context: waitDialogContext,
          barrierDismissible: false,
          builder: (waitDialogBuildContext) => StatefulBuilder(
            builder: (dialogContext, setDialogState) {
              int elapsedSeconds = 0;
              bool showStillWaiting = false;

              Timer.periodic(const Duration(seconds: 1), (timer) {
                if (!mounted || _isCancelled) {
                  timer.cancel();
                  return;
                }
                elapsedSeconds++;
                if (elapsedSeconds >= 15 && !showStillWaiting) {
                  showStillWaiting = true;
                  setDialogState(() {});
                }
              });

              return AlertDialog(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(
                      showStillWaiting
                          ? 'Still waiting for confirmation...\nPlease check your phone'
                          : 'Check your phone for M-Pesa prompt',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text('Enter your PIN to confirm payment', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: () {
                        _isCancelled = true;
                        Navigator.pop(waitDialogBuildContext);
                      },
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              );
            },
          ),
        );

        if (_isCancelled) {
          _isProcessingPayment = false;
          if (!mounted) return PaymentStatus.failed;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Payment cancelled.'), backgroundColor: Colors.orange));
          return PaymentStatus.failed;
        }

        if (!mounted) {
          _isProcessingPayment = false;
          return PaymentStatus.failed;
        }

        final paymentStatus = await _waitForPaymentCallback(
          _currentCheckoutRequestID,
          isCancelledFn: () => _isCancelled,
        );

        _isProcessingPayment = false;

        if (!mounted) return paymentStatus;

        if (paymentStatus == PaymentStatus.success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Payment received! Processing order...'), backgroundColor: Colors.green),
          );
          return PaymentStatus.success;
        } else if (_isCancelled) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Payment cancelled.'), backgroundColor: Colors.orange));
          return PaymentStatus.failed;
        } else {
          return await _showPendingDialogAndRetry();
        }
      } else {
        Navigator.pop(context);
        _isProcessingPayment = false;
        final errorMsg = result?['error'] ?? 'Unknown error';
        print('STK Push ERROR: $errorMsg');
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Error: $errorMsg'), backgroundColor: Colors.red));
        }
        return PaymentStatus.failed;
      }
    } catch (e) {
      _closeAllDialogs();
      _isProcessingPayment = false;
      print('STK Push Exception: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
      return PaymentStatus.failed;
    }
  }

  Future<PaymentStatus> _showPendingDialogAndRetry() async {
    final retryResult = await showDialog<PaymentStatus>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.hourglass_empty, color: Colors.orange, size: 48),
        title: const Text('Payment May Be Processing'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No payment confirmation received yet.', textAlign: TextAlign.center),
            const SizedBox(height: 8),
            const Text(
              'If you already paid, your payment may still be processing. Check your M-Pesa SMS for confirmation.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const Text('Did the payment go through?', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, PaymentStatus.pending),
            child: const Text('Check Payment Status'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, PaymentStatus.failed),
            child: const Text('Payment Failed'),
          ),
        ],
      ),
    );

    if (retryResult == PaymentStatus.pending) {
      final status = await _checkPaymentStatus(_currentCheckoutRequestID);
      if (status == PaymentStatus.success) {
        if (!mounted) return PaymentStatus.failed;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment confirmed! Processing order...'), backgroundColor: Colors.green),
        );
        return PaymentStatus.success;
      } else if (status == PaymentStatus.pending) {
        if (!mounted) return PaymentStatus.pending;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment still pending. Please check later or contact support if amount was deducted.'),
            backgroundColor: Colors.orange,
          ),
        );
        return PaymentStatus.pending;
      } else {
        if (!mounted) return PaymentStatus.failed;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Payment failed. Please try again.'), backgroundColor: Colors.red));
        return PaymentStatus.failed;
      }
    } else if (retryResult == PaymentStatus.failed) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Payment failed. Please try again.'), backgroundColor: Colors.red));
      return PaymentStatus.failed;
    }

    return PaymentStatus.pending;
  }

  Future<void> _checkout(BuildContext context, CartProvider cartProvider) async {
    try {
      final authProvider = context.read<AuthProvider>();
      final user = authProvider.user;

      if (user == null) {
        authProvider.setSelectedRole(UserRole.buyer);
        if (mounted) {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignupScreen()));
        }
        return;
      }

      if (_isProcessingPayment) return;

      print('🚀 Checkout started');

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          content: Row(
            children: [const CircularProgressIndicator(), const SizedBox(width: 16), const Text('Processing...')],
          ),
        ),
      );

      final totalAmount = cartProvider.total.toInt();
      print('💰 Total amount: $totalAmount');

      final paymentStatus = await _callMakePayment();

      print('📦 Payment Status: $paymentStatus');

      Navigator.pop(context);

      if (paymentStatus != PaymentStatus.success) {
        print('❌ Payment not successful');
        return;
      }

      print('✅ Payment success, proceeding with order...');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Payment Successful!'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 30),
          action: SnackBarAction(label: 'OK', textColor: Colors.white, onPressed: () {}),
        ),
      );

      final confirmOrder = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm Order'),
          content: const Text('Do you want to confirm your order?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Confirm')),
          ],
        ),
      );

      if (confirmOrder != true) {
        print('❌ Order confirmation cancelled');
        return;
      }

      print('✅ Order confirmed, creating order...');

      if (!mounted) return;

      final loadingOverlay =
          Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const Scaffold(body: Center(child: CircularProgressIndicator())),
                ),
              )
              as Future<Object?>;

      try {
        final authProvider = context.read<AuthProvider>();
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(authProvider.user!.uid).get();
        final userData = userDoc.data() ?? {};

        for (final item in cartProvider.items) {
          final order = OrderModel(
            orderId: '',
            buyerId: authProvider.user!.uid,
            buyerName: userData['name'] ?? '',
            buyerPhone: userData['phone'] ?? '',
            buyerEmail: authProvider.user!.email ?? '',
            sellerId: item.sellerId ?? '',
            sellerName: '',
            productId: item.productId,
            productName: item.name,
            productImage: item.imageUrl,
            quantity: item.quantity,
            size: item.selectedSize,
            totalPrice: item.total,
            status: OrderStatus.pending,
            createdAt: DateTime.now(),
          );

          await _orderService.createOrder(order);
        }

        if (!mounted) return;

        cartProvider.clearCart();

        if (!mounted) return;

        Navigator.pop(context);

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Order placed successfully!'), backgroundColor: Colors.green));

        if (!mounted) return;

        Navigator.pop(context);
      } catch (e) {
        print('🔥 ORDER ERROR: $e');
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Order Error: $e'), backgroundColor: Colors.red));
        }
      }
    } catch (e, stackTrace) {
      print('🔥 CHECKOUT ERROR: $e');
      print('📍 STACKTRACE: $stackTrace');

      if (mounted) {
        Navigator.pop(context); // close loading dialog

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Checkout Error: $e'), backgroundColor: Colors.red));
      }
    }
  }
}
