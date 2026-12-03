import 'dart:async';
import 'dart:developer' as developer;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  if (kDebugMode) {
    developer.log('Handling background push notification: ${message.messageId}', name: 'NotificationService');
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  String? _cachedFcmToken;
  String? get fcmToken => _cachedFcmToken;

  Function(String token)? onTokenRefreshed;

  final StreamController<Map<String, dynamic>> _foregroundController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _openedController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get foregroundMessageStream => _foregroundController.stream;
  Stream<Map<String, dynamic>> get notificationOpenedStream => _openedController.stream;

  Map<String, dynamic> _toEventMap(RemoteMessage message) => {
        'title': message.notification?.title ?? message.data['title']?.toString() ?? 'BeatPilot Alert',
        'body': message.notification?.body ?? message.data['body']?.toString() ?? '',
        'data': Map<String, dynamic>.from(message.data),
      };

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

      if (kDebugMode) {
        developer.log('FCM Authorization status: ${settings.authorizationStatus}', name: 'NotificationService');
      }

      // Set foreground presentation options
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Fetch initial device FCM token
      _cachedFcmToken = await messaging.getToken();
      if (kDebugMode) {
        developer.log('Initial FCM Token fetched', name: 'NotificationService');
      }

      // Listen for token updates
      messaging.onTokenRefresh.listen((newToken) {
        _cachedFcmToken = newToken;
        if (kDebugMode) {
          developer.log('FCM Token refreshed', name: 'NotificationService');
        }
        if (onTokenRefreshed != null) {
          onTokenRefreshed!(newToken);
        }
      });

      // Handle foreground notifications
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (kDebugMode) {
          developer.log('Foreground push notification received', name: 'NotificationService');
        }
        _foregroundController.add(_toEventMap(message));
      });

      // Handle notification opened when app is in background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        if (kDebugMode) {
          developer.log('Notification clicked while in background', name: 'NotificationService');
        }
        _openedController.add(_toEventMap(message));
      });

      // Check if app was opened directly from a terminated state notification
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        if (kDebugMode) {
          developer.log('App opened from terminated state via notification', name: 'NotificationService');
        }
        _openedController.add(_toEventMap(initialMessage));
      }
    } catch (e, stack) {
      if (kDebugMode) {
        developer.log('Error initializing Firebase / FCM: $e', error: e, stackTrace: stack, name: 'NotificationService');
      }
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
