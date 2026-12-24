import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../app/app_role.dart';
import '../config/app_config.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class NotificationService {
  NotificationService._();

  static final instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final _tokenController = StreamController<String>.broadcast();
  final _messageController = StreamController<Map<String, String>>.broadcast();

  bool _initialized = false;
  String? _latestToken;

  String? get latestToken => _latestToken;
  bool get isInitialized => _initialized;

  Stream<String> get onToken {
    return Stream.multi((controller) {
      final token = _latestToken;
      if (token != null) controller.add(token);
      final subscription = _tokenController.stream.listen(controller.add);
      controller.onCancel = subscription.cancel;
    });
  }

  Stream<Map<String, String>> get onNotificationOpened =>
      _messageController.stream;

  Future<void> initialize(AppRole role) async {
    if (_initialized || kIsWeb || !AppConfig.enableFirebase) return;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      const settings = InitializationSettings(android: androidSettings);
      await _localNotifications.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          _messageController.add({
            if (response.payload != null) 'order_id': response.payload!,
          });
        },
      );

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      messaging.onRegistered.listen(_handleToken);
      FirebaseMessaging.onMessage.listen((message) {
        _handleMessageData(message);
        _showForegroundNotification(message);
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageData);

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) _handleMessageData(initialMessage);

      await messaging.register();
      _initialized = true;

      if (kDebugMode) {
        debugPrint('FCM registration started for ${role.name}');
      }
    } catch (error) {
      // Notifications must never block the app from opening. The token will
      // be retried on the next launch or after the user signs in again.
      if (kDebugMode) debugPrint('FCM initialization failed: $error');
    }
  }

  void _handleToken(String token) {
    if (token.isEmpty || token == _latestToken) return;
    _latestToken = token;
    _tokenController.add(token);
  }

  void _handleMessageData(RemoteMessage message) {
    _messageController.add({
      for (final entry in message.data.entries)
        entry.key: entry.value.toString(),
    });
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    const androidDetails = AndroidNotificationDetails(
      'endna_orders',
      'طلبات عندنا',
      channelDescription: 'تنبيهات الطلبات وحالة الدفع',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      category: AndroidNotificationCategory.message,
      visibility: NotificationVisibility.public,
    );
    const details = NotificationDetails(android: androidDetails);

    await _localNotifications.show(
      id: message.messageId?.hashCode ?? message.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: details,
      payload: message.data['order_id']?.toString(),
    );
  }
}
