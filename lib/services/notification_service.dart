import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationChannels {
  static const String orders = 'orders_channel';
  static const String ordersName = 'Order Notifications';
  static const String messages = 'messages_channel';
  static const String messagesName = 'Message Notifications';
  static const String payments = 'payments_channel';
  static const String paymentsName = 'Payment Notifications';
}

class NotificationPayloads {
  static const String order = 'ORDER';
  static const String message = 'MESSAGE';
  static const String payment = 'PAYMENT';
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;
  static Function(String)? _onNotificationPayload;

  static void setNotificationPayloadCallback(Function(String) callback) {
    _onNotificationPayload = callback;
  }

  static Future<void> initialize() async {
    if (_isInitialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    await _createNotificationChannels();
    _isInitialized = true;
  }

  static Future<void> _createNotificationChannels() async {
    final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          NotificationChannels.orders,
          NotificationChannels.ordersName,
          description: 'Notifications for new orders',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );

      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          NotificationChannels.messages,
          NotificationChannels.messagesName,
          description: 'Notifications for new messages',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );

      await androidPlugin.createNotificationChannel(
        const AndroidNotificationChannel(
          NotificationChannels.payments,
          NotificationChannels.paymentsName,
          description: 'Notifications for payment updates',
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
        ),
      );
    }
  }

  static void _onNotificationTapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    debugPrint('Notification tapped with payload: $payload');

    if (_onNotificationPayload != null) {
      _onNotificationPayload!(payload);
    } else {
      _pendingPayload = payload;
    }
  }

  static String? _pendingPayload;

  static void handleAppStarted() {
    if (_pendingPayload != null && _onNotificationPayload != null) {
      _onNotificationPayload!(_pendingPayload!);
      _pendingPayload = null;
    }
  }

  static Future<bool> requestPermissions() async {
    final androidPlugin = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin != null) {
      final granted = await androidPlugin.requestNotificationsPermission();
      return granted ?? false;
    }
    return false;
  }

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    String channelId = NotificationChannels.orders,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      channelId,
      _getChannelName(channelId),
      channelDescription: _getChannelDescription(channelId),
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    final details = NotificationDetails(android: androidDetails);

    await _notifications.show(
      id,
      title,
      body,
      details,
      payload: payload,
    );
  }

  static String _getChannelName(String channelId) {
    switch (channelId) {
      case NotificationChannels.orders:
        return NotificationChannels.ordersName;
      case NotificationChannels.messages:
        return NotificationChannels.messagesName;
      case NotificationChannels.payments:
        return NotificationChannels.paymentsName;
      default:
        return 'Notifications';
    }
  }

  static String _getChannelDescription(String channelId) {
    switch (channelId) {
      case NotificationChannels.orders:
        return 'Notifications for new orders';
      case NotificationChannels.messages:
        return 'Notifications for new messages';
      case NotificationChannels.payments:
        return 'Notifications for payment updates';
      default:
        return 'App notifications';
    }
  }

  static Future<void> showOrderNotification({
    required int id,
    required String title,
    required String body,
    String? orderId,
  }) async {
    final payload = orderId != null
        ? '${NotificationPayloads.order}:$orderId'
        : NotificationPayloads.order;

    await showNotification(
      id: id,
      title: title,
      body: body,
      payload: payload,
      channelId: NotificationChannels.orders,
    );
  }

  static Future<void> showMessageNotification({
    required int id,
    required String title,
    required String body,
    String? chatId,
  }) async {
    final payload = chatId != null
        ? '${NotificationPayloads.message}:$chatId'
        : NotificationPayloads.message;

    await showNotification(
      id: id,
      title: title,
      body: body,
      payload: payload,
      channelId: NotificationChannels.messages,
    );
  }

  static Future<void> showPaymentNotification({
    required int id,
    required String title,
    required String body,
    String? orderId,
  }) async {
    final payload = orderId != null
        ? '${NotificationPayloads.payment}:$orderId'
        : NotificationPayloads.payment;

    await showNotification(
      id: id,
      title: title,
      body: body,
      payload: payload,
      channelId: NotificationChannels.payments,
    );
  }
}