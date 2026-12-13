import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class PushNotifications {
  PushNotifications._();

  static late SupabaseClient _client;
  static bool _initialized = false;
  static String? _registeredUserId;
  static String? _registeredToken;
  static StreamSubscription<AuthState>? _authSubscription;

  static final navigatorKey = GlobalKey<NavigatorState>();
  static final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  static final ValueNotifier<String?> pendingTestId = ValueNotifier<String?>(null);

  static const _pendingTestKey = 'trishakti_pending_test_id';
  static const _queuedNotificationKey = 'trishakti_queued_notification';

  static Future<void> initialize({required SupabaseClient client}) async {
    if (_initialized) return;
    _client = client;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleOpenedMessage);
    FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      final user = _client.auth.currentUser;
      if (user != null) await _saveToken(user.id, token);
    });

    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) await _rememberOpenedMessage(initialMessage);

    _authSubscription = _client.auth.onAuthStateChange.listen((state) async {
      final user = state.session?.user;
      if (user != null) {
        await registerForUser(user.id);
        await _flushQueuedNotification();
      } else {
        await unregisterCurrentToken();
      }
    });

    final currentUser = _client.auth.currentUser;
    if (currentUser != null) {
      await registerForUser(currentUser.id);
      await _flushQueuedNotification();
    }
    _initialized = true;
  }

  static Future<void> registerForUser(String userId) async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true, badge: true, sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await _saveToken(userId, token);
    } catch (error) {
      debugPrint('FCM token registration failed: $error');
    }
  }

  static Future<void> _saveToken(String userId, String token) async {
    await _client.from('app_push_tokens').upsert({
      'user_id': userId,
      'fcm_token': token,
      'platform': 'android',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'fcm_token');
    _registeredUserId = userId;
    _registeredToken = token;
  }

  static Future<void> unregisterCurrentToken() async {
    final userId = _registeredUserId;
    final token = _registeredToken;
    if (userId == null || token == null) return;
    try {
      await _client.from('app_push_tokens')
          .delete().eq('user_id', userId).eq('fcm_token', token);
    } catch (error) {
      debugPrint('FCM token unlink failed: $error');
    } finally {
      _registeredUserId = null;
      _registeredToken = null;
    }
  }

  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    await _storeOrQueueNotification(message, opened: false);
    final title = message.notification?.title ?? 'Trishakti Update';
    final body = message.notification?.body ?? 'A new academy notification has arrived.';
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(body.isEmpty ? title : '$title\n$body'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'OPEN',
          onPressed: () => _rememberOpenedMessage(message),
        ),
      ),
    );
  }

  static Future<void> _handleOpenedMessage(RemoteMessage message) async {
    await _rememberOpenedMessage(message);
  }

  static Future<void> _rememberOpenedMessage(RemoteMessage message) async {
    final testId = message.data['test_id']?.toString();
    if (testId != null && testId.isNotEmpty) await setPendingTestId(testId);
    await _storeOrQueueNotification(message, opened: true);
  }

  static Future<void> setPendingTestId(String testId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingTestKey, testId);
    pendingTestId.value = testId;
  }

  static Future<String?> getPendingTestId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_pendingTestKey);
  }

  static Future<void> clearPendingTestId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingTestKey);
    pendingTestId.value = null;
  }

  static Future<void> _storeOrQueueNotification(
    RemoteMessage message, {
    required bool opened,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_queuedNotificationKey, jsonEncode({
        'title': message.notification?.title ?? 'Trishakti Update',
        'body': message.notification?.body ?? '',
        'data': message.data,
        'opened': opened,
      }));
      return;
    }

    final notificationId = message.data['notification_id']?.toString();
    if (notificationId != null && notificationId.isNotEmpty) {
      if (opened) {
        try {
          await _client.from('app_notifications').update({
            'read_at': DateTime.now().toUtc().toIso8601String(),
          }).eq('id', notificationId).eq('user_id', user.id);
        } catch (error) {
          debugPrint('Could not mark notification as read: $error');
        }
      }
      return;
    }

    try {
      await _client.from('app_notifications').insert({
        'user_id': user.id,
        'title': message.notification?.title ?? 'Trishakti Update',
        'body': message.notification?.body ?? '',
        'data': message.data,
        if (opened) 'read_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (error) {
      debugPrint('Could not save notification history: $error');
    }
  }

  static Future<void> _flushQueuedNotification() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_queuedNotificationKey);
    if (raw == null || raw.isEmpty || _client.auth.currentUser == null) return;
    try {
      final payload = jsonDecode(raw) as Map<String, dynamic>;
      final data = Map<String, dynamic>.from(payload['data'] ?? {});
      await _client.from('app_notifications').insert({
        'user_id': _client.auth.currentUser!.id,
        'title': payload['title'] ?? 'Trishakti Update',
        'body': payload['body'] ?? '',
        'data': data,
        if (payload['opened'] == true)
          'read_at': DateTime.now().toUtc().toIso8601String(),
      });
      await prefs.remove(_queuedNotificationKey);
    } catch (error) {
      debugPrint('Could not save queued notification: $error');
    }
  }
}
