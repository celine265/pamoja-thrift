import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class FCMService {
  static FirebaseMessaging? _messaging;
  static bool _isInitialized = false;
  static String? _fcmToken;
  static Function(Map<String, dynamic>)? _onMessageCallback;

  static void setMessageCallback(Function(Map<String, dynamic>) callback) {
    _onMessageCallback = callback;
    if (_pendingMessage != null) {
      callback(_pendingMessage!);
      _pendingMessage = null;
    }
  }

  static Future<void> initialize() async {
    if (_isInitialized) return;

    _messaging = FirebaseMessaging.instance;

    await _requestPermission();
    await _getToken();

    _setupForegroundHandler();
    _setupBackgroundHandler();
    _setupTokenRefreshHandler();

    _isInitialized = true;
    debugPrint('FCM Service initialized');
  }

  static Future<void> _requestPermission() async {
    final settings = await _messaging?.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (settings?.authorizationStatus == AuthorizationStatus.authorized) {
      debugPrint('FCM permission granted');
    } else if (settings?.authorizationStatus == AuthorizationStatus.provisional) {
      debugPrint('FCM provisional permission granted');
    } else {
      debugPrint('FCM permission not granted: ${settings?.authorizationStatus}');
    }
  }

  static Future<void> _getToken() async {
    try {
      _fcmToken = await _messaging?.getToken();
      debugPrint('FCM Token: ${_fcmToken ?? "null"}');
      if (_fcmToken != null) {
        await _saveTokenToFirestore(_fcmToken!);
      }
    } catch (e) {
      debugPrint('Error getting FCM token: $e');
    }
  }

  static Future<void> _saveTokenToFirestore(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'fcmTokens': FieldValue.arrayUnion([token])},
        SetOptions(merge: true),
      );
      debugPrint('FCM token saved to Firestore for user ${user.uid}');
    } catch (e) {
      debugPrint('Error saving FCM token to Firestore: $e');
    }
  }

  static void _setupTokenRefreshHandler() {
    _messaging?.onTokenRefresh.listen((newToken) {
      debugPrint('FCM token refreshed: $newToken');
      _fcmToken = newToken;
      _saveTokenToFirestore(newToken);
    });
  }

  static Future<void> refreshToken() async {
    try {
      _fcmToken = await _messaging?.getToken();
      debugPrint('FCM Token refreshed');
      if (_fcmToken != null) {
        await _saveTokenToFirestore(_fcmToken!);
      }
    } catch (e) {
      debugPrint('Error refreshing FCM token: $e');
    }
  }

  static String? get fcmToken => _fcmToken;

  static void _setupForegroundHandler() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('FCM foreground message: ${message.notification?.title}');
      _handleMessage(message);
    });
  }

  @pragma('vm:entry-point')
  static Future<void> _onBackgroundMessage(RemoteMessage message) async {
    debugPrint('FCM background message: ${message.notification?.title}');
    _handleMessage(message);
  }

  static void _setupBackgroundHandler() {
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('FCM background message opened app');
      _handleMessage(message);
    });
  }

  static void _handleMessage(RemoteMessage message) {
    final data = message.data;
    debugPrint('FCM message data: $data');

    if (_onMessageCallback != null) {
      _onMessageCallback!(data);
    } else {
      _pendingMessage = data;
    }
  }

  static Map<String, dynamic>? _pendingMessage;

  static Map<String, dynamic>? get pendingMessage => _pendingMessage;

  static void clearPendingMessage() {
    _pendingMessage = null;
  }

  static Future<void> subscribeSellerTopic(String sellerId) async {
    final topic = 'seller_$sellerId';
    try {
      await _messaging?.subscribeToTopic(topic);
      debugPrint('Subscribed to topic: $topic');
    } catch (e) {
      debugPrint('Error subscribing to topic: $e');
    }
  }

  static Future<void> unsubscribeSellerTopic(String sellerId) async {
    final topic = 'seller_$sellerId';
    try {
      await _messaging?.unsubscribeFromTopic(topic);
      debugPrint('Unsubscribed from topic: $topic');
    } catch (e) {
      debugPrint('Error unsubscribing from topic: $e');
    }
  }

  static Future<void> subscribeBuyerTopic(String buyerId) async {
    final topic = 'buyer_$buyerId';
    try {
      await _messaging?.subscribeToTopic(topic);
      debugPrint('Subscribed to topic: $topic');
    } catch (e) {
      debugPrint('Error subscribing to topic: $e');
    }
  }

  static Future<void> unsubscribeBuyerTopic(String buyerId) async {
    final topic = 'buyer_$buyerId';
    try {
      await _messaging?.unsubscribeFromTopic(topic);
      debugPrint('Unsubscribed from topic: $topic');
    } catch (e) {
      debugPrint('Error unsubscribing from topic: $e');
    }
  }

  static Future<void> handleInitialMessage() async {
    final message = await _messaging?.getInitialMessage();
    if (message != null) {
      debugPrint('FCM initial message');
      _handleMessage(message);
    }
  }
}