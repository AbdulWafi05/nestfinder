// Phone notifications while the app is CLOSED, using Firebase Cloud Messaging.
// Only the messaging part of Firebase is used; data and login stay on Supabase.
//
// How it works:
//   1. After login this phone gets an FCM token and saves it to Supabase
//      (device_tokens, via register_device_token()).
//   2. When a row is inserted into `notifications`, a Database Webhook calls
//      the Edge Function `send-push`, which sends it to that user's phones.
//   3. Tapping the phone notification opens the same screen as tapping it in
//      the Alerts list (openNotificationTarget).
// Switched off (and harmless) until the kFirebase* values in config.dart are
// filled in. Android only for now (iOS needs an Apple APNs key as well).
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'config.dart';
import 'notification_service.dart';

class PushService {
  PushService._();

  static bool get configured =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      kFirebaseApiKey.isNotEmpty &&
      kFirebaseAppId.isNotEmpty &&
      kFirebaseSenderId.isNotEmpty &&
      kFirebaseProjectId.isNotEmpty;

  static bool _ready = false;

  /// true once Firebase started and this phone can receive push.
  static bool get enabled => _ready;

  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  /// Call after login. Never throws and never blocks the app.
  static Future<void> register() async {
    if (!configured) return;
    try {
      if (!_ready) {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(
            options: const FirebaseOptions(
              apiKey: kFirebaseApiKey,
              appId: kFirebaseAppId,
              messagingSenderId: kFirebaseSenderId,
              projectId: kFirebaseProjectId,
            ),
          );
        }
        _ready = true;
        // App was in the background and the user tapped the notification.
        FirebaseMessaging.onMessageOpenedApp.listen(_open);
        // A new token can be issued at any time.
        FirebaseMessaging.instance.onTokenRefresh.listen(_save);
      }
      final m = FirebaseMessaging.instance;
      final perm = await m.requestPermission(); // Android 13+ asks here
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await m.getToken();
      if (token != null) await _save(token);
      // App was closed and the user tapped the notification to start it.
      final first = await m.getInitialMessage();
      if (first != null) await _open(first);
    } catch (e) {
      debugPrint('push: $e');
    }
  }

  /// Call before signing out so this phone stops getting that account's alerts.
  static Future<void> unregister() async {
    if (!_ready) return;
    try {
      final m = FirebaseMessaging.instance;
      final token = await m.getToken();
      if (token != null) {
        await _db.rpc('unregister_device_token', params: {'p_token': token});
      }
      await m.deleteToken();
    } catch (e) {
      debugPrint('push: $e');
    }
  }

  static Future<void> _save(String token) async {
    if (_db.auth.currentUser == null) return;
    try {
      await _db.rpc(
        'register_device_token',
        params: {'p_token': token, 'p_platform': defaultTargetPlatform.name},
      );
    } catch (e) {
      debugPrint('push: could not save token: $e');
    }
  }

  static Future<void> _open(RemoteMessage m) async {
    final d = m.data;
    await openNotificationTarget(
      AppNotification.fromMap({
        'id': d['notification_id'] ?? '',
        'category': d['category'] ?? 'system',
        'data': Map<String, dynamic>.from(d),
      }),
    );
  }
}
