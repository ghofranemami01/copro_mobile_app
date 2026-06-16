import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:vibration/vibration.dart';
import '../../data/repositories/firestore_service.dart';

class PushNotificationsService {
  PushNotificationsService._privateConstructor();
  static final PushNotificationsService _instance =
      PushNotificationsService._privateConstructor();
  factory PushNotificationsService() => _instance;

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirestoreService _fs = FirestoreService();
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static final AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'syndipro_high_importance',
    'SyndiPRO notifications',
    description: 'Notifications importantes de la copropriété',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
    vibrationPattern: Int64List.fromList(const [0, 300, 200, 300]),
  );

  Future<void> init() async {
    try {
      await _initLocalNotifications();

      // Demander la permission (iOS)
      if (Platform.isIOS) {
        await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      if (Platform.isAndroid) {
        await _localNotifications
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      // Récupérer le token et sauvegarder
      final token = await _messaging.getToken();
      if (kDebugMode) print('[Push] FCM token: $token');
      if (token != null) await saveToken(token);

      // Handlers
      FirebaseMessaging.onMessage.listen((message) async {
        if (kDebugMode) print('[Push] onMessage: ${message.data}');
        await _showLocalNotification(message);
        await _handleForegroundMessage(message);
      });

      FirebaseMessaging.onMessageOpenedApp.listen((message) async {
        if (kDebugMode) print('[Push] onMessageOpenedApp: ${message.data}');
        // Optionnel: naviguer selon payload
      });

      // Background messages are handled by firebase_messaging native handlers
    } catch (e) {
      if (kDebugMode) print('[Push] init error: $e');
    }
  }

  Future<void> _initLocalNotifications() async {
    // flutter_local_notifications is not supported on web (API signatures differ).
    if (kIsWeb) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(settings: initSettings);

    final androidPlugin =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_channel);
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    // Do not attempt to show local notifications on web (different implementation).
    if (kIsWeb) return;
    final title =
        message.notification?.title ?? message.data['title'] ?? 'Notification';
    final body = message.notification?.body ?? message.data['body'] ?? '';
    // récupérer préférences utilisateur si possible
    bool playSound = true;
    bool enableVibration = true;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final settings = await _fs.getUserSettings(user.uid);
        final prefs = settings?.notificationPreferences;
        playSound = prefs == null ? true : (prefs['sound'] ?? true);
        enableVibration = prefs == null ? true : (prefs['vibration'] ?? true);
      }
    } catch (e) {
      if (kDebugMode) print('[Push] error reading settings: $e');
    }

    final androidDetails = AndroidNotificationDetails(
      'syndipro_high_importance',
      'SyndiPRO notifications',
      channelDescription: 'Notifications importantes de la copropriété',
      importance: Importance.max,
      priority: Priority.high,
      playSound: playSound,
      enableVibration: enableVibration,
      vibrationPattern:
          enableVibration ? Int64List.fromList([0, 300, 200, 300]) : null,
      icon: '@mipmap/ic_launcher',
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(
          presentAlert: true, presentBadge: true, presentSound: playSound),
    );

    await _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: details,
      payload: message.data.isNotEmpty ? message.data.toString() : null,
    );
  }

  Future<void> handleBackgroundMessage(RemoteMessage message) async {
    if (kDebugMode) print('[Push] background message: ${message.data}');

    // In background isolate we must initialize a local notifications
    // plugin instance inside this isolate to show a notification.
    try {
      if (!kIsWeb) {
        final FlutterLocalNotificationsPlugin bgLocal =
            FlutterLocalNotificationsPlugin();

        const androidSettings =
            AndroidInitializationSettings('@mipmap/ic_launcher');
        const iosSettings = DarwinInitializationSettings();
        const initSettings = InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        );

        await bgLocal.initialize(settings: initSettings);

        final androidPlugin = bgLocal.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.createNotificationChannel(_channel);

        final title = message.notification?.title ??
            message.data['title'] ??
            'Notification';
        final body = message.notification?.body ?? message.data['body'] ?? '';

        final androidDetails = AndroidNotificationDetails(
          'syndipro_high_importance',
          'SyndiPRO notifications',
          channelDescription: 'Notifications importantes de la copropriété',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 300, 200, 300]),
          icon: '@mipmap/ic_launcher',
        );

        final details = NotificationDetails(
          android: androidDetails,
          iOS: DarwinNotificationDetails(
              presentAlert: true, presentBadge: true, presentSound: true),
        );

        await bgLocal.show(
          id: message.hashCode,
          title: title,
          body: body,
          notificationDetails: details,
          payload: message.data.isNotEmpty ? message.data.toString() : null,
        );
      }
    } catch (e) {
      if (kDebugMode) print('[Push] background local notify error: $e');
    }

    // Still persist the notification in Firestore
    await _handleForegroundMessage(message);
  }

  Future<void> saveToken(String token) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final docId = token;
      final data = {
        'token': token,
        'userId': user?.uid,
        'platform': Platform.operatingSystem,
        'createdAt': FieldValue.serverTimestamp(),
      };

      await _firestore.collection('fcm_tokens').doc(docId).set(data);
    } catch (e) {
      // Ne pas bloquer l'app si permission denied
      if (kDebugMode) print('[Push] Impossible de sauvegarder le token: $e');
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // respect user preferences for vibration
      bool shouldVibrate = true;
      try {
        final settings = await _fs.getUserSettings(user.uid);
        final prefs = settings?.notificationPreferences;
        shouldVibrate = prefs == null ? true : (prefs['vibration'] ?? true);
      } catch (e) {
        if (kDebugMode) print('[Push] error reading settings for vibrate: $e');
      }

      if (shouldVibrate && (await Vibration.hasVibrator() ?? false)) {
        Vibration.vibrate(duration: 250);
      }

      final title = message.notification?.title ??
          message.data['title'] ??
          'Notification';
      final body = message.notification?.body ?? message.data['body'] ?? '';
      final type = message.data['type'];

      // Enregistrer dans la collection notifications de l'utilisateur
      await _fs.addNotification(user.uid, title, body, type: type);
    } catch (e) {
      if (kDebugMode) print('[Push] handleForegroundMessage error: $e');
    }
  }

  /// Met à jour les paramètres du canal Android (son / vibration).
  Future<void> updateChannelSettings(
      {required bool playSound, required bool enableVibration}) async {
    final androidPlugin =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final newChannel = AndroidNotificationChannel(
      'syndipro_high_importance',
      'SyndiPRO notifications',
      description: 'Notifications importantes de la copropriété',
      importance: Importance.max,
      playSound: playSound,
      enableVibration: enableVibration,
      vibrationPattern:
          enableVibration ? Int64List.fromList(const [0, 300, 200, 300]) : null,
    );

    await androidPlugin?.createNotificationChannel(newChannel);
  }
}
