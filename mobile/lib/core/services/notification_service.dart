import 'dart:developer' as developer;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  developer.log('Handling background push notification: ${message.messageId}', name: 'NotificationService');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  String? _cachedFcmToken;
  String? get fcmToken => _cachedFcmToken;

  Function(String token)? onTokenRefreshed;

  Future<void> initialize() async {
    try {
      await Firebase.initializeApp();

      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;

      // Request notification permissions for Android 13+ & iOS
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      developer.log('FCM Authorization status: ${settings.authorizationStatus}', name: 'NotificationService');

      // Set foreground presentation options
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Fetch initial device FCM token
      _cachedFcmToken = await messaging.getToken();
      developer.log('Initial FCM Token: $_cachedFcmToken', name: 'NotificationService');

      // Listen for token updates
      messaging.onTokenRefresh.listen((newToken) {
        _cachedFcmToken = newToken;
        developer.log('FCM Token refreshed: $newToken', name: 'NotificationService');
        if (onTokenRefreshed != null) {
          onTokenRefreshed!(newToken);
        }
      });

      // Handle foreground notifications
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        developer.log('Foreground push notification received: ${message.notification?.title}', name: 'NotificationService');
        // Foreground messages can trigger in-app snackbars or banner alerts
      });

      // Handle notification opened when app is in background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        developer.log('Notification clicked while in background: ${message.data}', name: 'NotificationService');
      });

      // Check if app was opened directly from a terminated state notification
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        developer.log('App opened from terminated state via notification: ${initialMessage.data}', name: 'NotificationService');
      }
    } catch (e, stack) {
      developer.log('Error initializing Firebase / FCM: $e', error: e, stackTrace: stack, name: 'NotificationService');
    }
  }

  Future<String?> getToken() async {
    if (_cachedFcmToken != null) return _cachedFcmToken;
    try {
      _cachedFcmToken = await FirebaseMessaging.instance.getToken();
      return _cachedFcmToken;
    } catch (e) {
      developer.log('Failed to fetch FCM token: $e', name: 'NotificationService');
      return null;
    }
  }
}
