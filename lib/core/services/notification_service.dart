import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import 'device_service.dart';
import 'storage_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static bool _firebaseInitialized = false;
  static Function(Map<String, dynamic> data)? onNotificationTap;
  static Map<String, dynamic>? _pendingTapData;

  static void setTapHandler(Function(Map<String, dynamic> data) handler) {
    onNotificationTap = handler;
    if (_pendingTapData != null) {
      final pending = _pendingTapData!;
      _pendingTapData = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        handler(pending);
      });
    }
  }

  static void _dispatchTap(Map<String, dynamic> data) {
    if (onNotificationTap != null) {
      onNotificationTap!(data);
    } else {
      _pendingTapData = data;
    }
  }

  static const AndroidNotificationChannel _alertsChannel = AndroidNotificationChannel(
    'aincharcha_alerts_v2',
    'আইনচর্চা নোটিফিকেশন',
    description: 'লাইভ ক্লাস, পরীক্ষা ও অন্যান্য গুরুত্বপূর্ণ নোটিফিকেশন',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static Future<void> init() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    const settings = InitializationSettings(android: androidInit, iOS: iosInit);

    try {
      await _localNotifications.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (NotificationResponse details) {
          if (details.payload != null && details.payload!.isNotEmpty) {
            try {
              final decoded = jsonDecode(details.payload!);
              if (decoded is Map<String, dynamic>) {
                _dispatchTap(decoded);
                return;
              }
            } catch (_) {}
            _dispatchTap({'action_url': details.payload});
          }
        },
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_alertsChannel);
      await androidPlugin?.requestNotificationsPermission();
    } catch (_) {
      // Graceful initialization fallback
    }
  }

  /// Initialize Firebase & FCM safely (no-op if google-services.json is not yet added).
  static Future<void> initFirebase() async {
    if (kIsWeb) return;

    try {
      await Firebase.initializeApp();
      _firebaseInitialized = true;

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Show local notification when a push arrives while app is in foreground
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final title =
            message.notification?.title ?? message.data['title']?.toString();
        final body =
            message.notification?.body ?? message.data['body']?.toString();
        if (title != null && body != null) {
          showNotification(
            id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            title: title,
            body: body,
            payload: jsonEncode(message.data),
          );
        }
      });

      // Handle notification tap when app is in background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        _dispatchTap(Map<String, dynamic>.from(message.data));
      });

      // Handle notification tap when app was terminated
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _dispatchTap(Map<String, dynamic>.from(initialMessage.data));
      }

      // Keep backend FCM token synced when refreshed
      messaging.onTokenRefresh.listen((newToken) {
        _sendFcmTokenToServer(newToken);
      });
    } catch (e) {
      _firebaseInitialized = false;
      debugPrint('Firebase init skipped/unavailable: $e');
    }
  }

  static Future<String?> getFcmToken() async {
    if (!_firebaseInitialized || kIsWeb) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  static Future<void> syncFcmTokenToServer() async {
    if (!_firebaseInitialized || kIsWeb) return;
    if (StorageService.getToken() == null) return;
    final token = await getFcmToken();
    if (token != null && token.isNotEmpty) {
      await _sendFcmTokenToServer(token);
    }
  }

  static Future<void> _sendFcmTokenToServer(String fcmToken) async {
    if (StorageService.getToken() == null) return;
    try {
      await ApiClient.dio.post(
        ApiEndpoints.updateFcmToken,
        data: {
          'fcm_token': fcmToken,
          'device_uuid': DeviceService.deviceUuid,
          'device_model': DeviceService.deviceModel,
        },
      );
    } catch (_) {
      // Non-blocking background sync
    }
  }

  static Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'aincharcha_alerts_v2',
      'আইনচর্চা নোটিফিকেশন',
      channelDescription: 'লাইভ ক্লাস, পরীক্ষা ও অন্যান্য গুরুত্বপূর্ণ নোটিফিকেশন',
      importance: Importance.max,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      ticker: title,
      color: const Color(0xFF022F97),
      showWhen: true,
    );
    final notificationDetails = NotificationDetails(android: androidDetails);
    await _localNotifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
      payload: payload,
    );
  }
}
