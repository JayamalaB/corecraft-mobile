import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Background message handler — must be a top-level function.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // TODO: initialise Firebase before handling if not already done.
  debugPrint('Background message received: ${message.messageId}');
}

class NotificationService {
  NotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Call once from [bootstrap] after [Firebase.initializeApp].
  static Future<void> initialize() async {
    // Register background handler.
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Request permission (iOS / web).
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('FCM permission: ${settings.authorizationStatus}');

    // Foreground message handler.
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      // TODO: show a local notification using flutter_local_notifications.
      debugPrint('Foreground message: ${message.notification?.title}');
    });

    // App opened from notification.
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      // TODO: navigate to the relevant screen based on message.data.
      debugPrint('Notification tap: ${message.data}');
    });
  }

  static Future<String?> getFcmToken() => _messaging.getToken();

  static Future<void> subscribeToTopic(String topic) =>
      _messaging.subscribeToTopic(topic);

  static Future<void> unsubscribeFromTopic(String topic) =>
      _messaging.unsubscribeFromTopic(topic);
}
