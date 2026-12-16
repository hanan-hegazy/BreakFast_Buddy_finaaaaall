import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:breakfast_buddy/core/services/firebase_emulator.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: FirebaseEmulator.options);

  debugPrint('Background message: ${message.messageId}');
}

class PushNotificationService {
  PushNotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'breakfast_buddy_channel',
    'Breakfast Buddy Notifications',
    description: 'Order updates and notifications',
    importance: Importance.high,
  );

  static bool _initialized = false;

  static bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static Future<void> initialize() async {
    if (_initialized || !_isSupportedPlatform) return;

    _initialized = true;

    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await _initializeLocalNotifications();

      // Notifications received while the app is open.
      FirebaseMessaging.onMessage.listen(_showForegroundNotification);

      // User taps a notification while the app is in background.
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        debugPrint('Notification opened: ${message.data}');
      });

      // User opens the app by tapping a notification.
      final initialMessage = await _messaging.getInitialMessage();

      if (initialMessage != null) {
        debugPrint('App opened from notification');
      }

      // Listen for FCM registration tokens.
      _messaging.onRegistered.listen((token) async {
        final user = FirebaseAuth.instance.currentUser;

        if (user != null) {
          await _saveToken(user.uid, token);
        }
      });

      // Request permission when a user signs in.
      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (user == null) return;

        await _requestPermission();
      });
    } catch (error) {
      debugPrint('PushNotificationService initialization failed: $error');
    }
  }

  static Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(settings: initializationSettings);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
  }

  static Future<void> _requestPermission() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      final allowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      if (!allowed) {
        debugPrint('Notification permission not granted');
        return;
      }

      await _messaging.register();
    } catch (error) {
      debugPrint('FCM registration error: $error');
    }
  }

  static Future<void> _saveToken(String userId, String token) async {
    try {
      final tokensCollection = FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('fcmTokens');

      final existing = await tokensCollection
          .where('token', isEqualTo: token)
          .limit(1)
          .get();

      final tokenData = {
        'token': token,
        'platform': defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (existing.docs.isEmpty) {
        await tokensCollection.add(tokenData);
      } else {
        await existing.docs.first.reference.set(
          tokenData,
          SetOptions(merge: true),
        );
      }

      debugPrint('FCM token saved for user: $userId');
    } catch (error) {
      debugPrint('Saving FCM token failed: $error');
    }
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'Breakfast Buddy';

    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';

    if (body.isEmpty) return;

    final notificationId =
        (message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch) &
        0x7fffffff;

    await _localNotifications.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'breakfast_buddy_channel',
          'Breakfast Buddy Notifications',
          channelDescription: 'Order updates and notifications',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}
