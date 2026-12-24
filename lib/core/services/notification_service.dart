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
  AuthorizationStatus? _permissionStatus;

  String? get latestToken => _latestToken;
  bool get isInitialized => _initialized;
  AuthorizationStatus? get permissionStatus => _permissionStatus;
  bool get permissionGranted =>
      _permissionStatus == AuthorizationStatus.authorized ||
      _permissionStatus == AuthorizationStatus.provisional;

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
      final permissionSettings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _permissionStatus = permissionSettings.authorizationStatus;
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

  Future<bool> requestPermissionAndRegister() async {
    if (kIsWeb || !AppConfig.enableFirebase) return false;
    try {
      await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      _permissionStatus = settings.authorizationStatus;
      if (!permissionGranted) return false;
      await messaging.register();
      return true;
    } catch (error) {
      if (kDebugMode) debugPrint('FCM permission request failed: $error');
      return false;
    }
  }

  Future<void> openNotificationSettings() async {
    if (kIsWeb) return;
    await _localNotifications.openAppNotificationSettings();
  }

  Future<void> showPendingOrderAlert({
    required String orderNumber,
    required String orderId,
  }) async {
    if (kIsWeb) return;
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
      fullScreenIntent: true,
    );
    await _localNotifications.show(
      id:
          900000 +
          (int.tryParse(orderNumber) ?? orderId.hashCode.abs() % 100000),
      title: 'طلب جديد مستني ردك',
      body: 'طلب #$orderNumber لسه ما اتقبلش أو اترفض',
      notificationDetails: const NotificationDetails(android: androidDetails),
      payload: orderId,
    );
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
