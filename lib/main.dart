import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/seller_dashboard_provider.dart';
import 'providers/theme_provider.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'screens/welcome_screen.dart';
import 'screens/buyer/buyer_main_screen.dart';
import 'screens/seller/seller_main_screen.dart';
import 'screens/buyer/orders_screen.dart';
import 'screens/buyer/chat_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (defaultTargetPlatform == TargetPlatform.android) {
    await FirebaseAppCheck.instance.activate(androidProvider: AndroidProvider.debug);
    await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(false);
  }

  await NotificationService.initialize();
  await NotificationService.requestPermissions();

  runApp(const PamojaThriftApp());
}

class PamojaThriftApp extends StatelessWidget {
  const PamojaThriftApp({super.key});

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    NotificationService.setNotificationPayloadCallback(_handleNotificationPayload);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => SellerDashboardProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            navigatorKey: navigatorKey,
            title: 'Pamoja Thrift',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            home: const SplashScreen(),
            routes: {
              '/order-details': (context) => const OrdersScreen(),
              '/chat': (context) {
                final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
                return ChatScreen(
                  conversationId: args?['conversationId'] ?? '',
                  otherUserId: args?['otherUserId'] ?? '',
                  otherUserName: args?['otherUserName'] ?? '',
                );
              },
              '/payment-summary': (context) => const OrdersScreen(),
            },
          );
        },
      ),
    );
  }

  void _handleNotificationPayload(String payload) {
    final parts = payload.split(':');
    if (parts.isEmpty) return;

    final type = parts[0];
    final id = parts.length > 1 ? parts[1] : null;

    switch (type) {
      case NotificationPayloads.order:
        if (id != null) {
          navigatorKey.currentState?.pushNamed('/order-details', arguments: {'orderId': id});
        }
        break;
      case NotificationPayloads.message:
        if (id != null) {
          navigatorKey.currentState?.pushNamed('/chat', arguments: {'conversationId': id});
        }
        break;
      case NotificationPayloads.payment:
        if (id != null) {
          navigatorKey.currentState?.pushNamed('/payment-summary', arguments: {'orderId': id});
        }
        break;
    }
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToHome();
  }

  Future<void> _navigateToHome() async {
    await Future.delayed(const Duration(milliseconds: 2000));
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const AuthGate()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/logos/2.png',
              width: 200,
              height: 200,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 32),
            const Text(
              'PAMOJA THRIFT',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 28,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'Shop Smart, Sell Easy, Dress Better',
                style: TextStyle(
                  color: AppColors.primary.withValues(alpha: 0.9),
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 48),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                strokeWidth: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    if (authProvider.isLoggedIn) {
      return const _DashboardRouter();
    } else {
      return const WelcomeScreen();
    }
  }
}

class _DashboardRouter extends StatefulWidget {
  const _DashboardRouter();

  @override
  State<_DashboardRouter> createState() => _DashboardRouterState();
}

class _DashboardRouterState extends State<_DashboardRouter> {
  bool _isLoading = true;
  bool _isSeller = false;

  @override
  void initState() {
    super.initState();
    _checkUserRole();
  }

  Future<void> _checkUserRole() async {
    final authProvider = context.read<AuthProvider>();
    final uid = authProvider.user?.uid;
    if (uid != null) {
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        if (doc.exists) {
          final role = doc.data()?['role'];
          if (mounted) {
            setState(() {
              _isSeller = role == 'seller';
              _isLoading = false;
            });
          }
          return;
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_isSeller) {
      return const SellerMainScreen();
    } else {
      return const BuyerMainScreen();
    }
  }
}