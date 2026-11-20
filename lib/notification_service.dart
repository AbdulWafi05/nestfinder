import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart' show AuthException;
import 'push_service.dart';

/// Lets the live hub show a banner / open a screen from anywhere in the app.
final GlobalKey<ScaffoldMessengerState> appMessenger =
    GlobalKey<ScaffoldMessengerState>();
final GlobalKey<NavigatorState> appNavKey = GlobalKey<NavigatorState>();

// ---------------------------------------------------------------------------
// Models
// ---------------------------------------------------------------------------
class AppNotification {
  final String id, category, title, body;
  final Map<String, dynamic> data;
  final bool isRead;
  final DateTime createdAt;

  AppNotification.fromMap(Map<String, dynamic> m)
    : id = m['id'].toString(),
      category = (m['category'] ?? 'system').toString(),
      title = (m['title'] ?? '').toString(),
      body = (m['body'] ?? '').toString(),
      data = m['data'] is Map
          ? Map<String, dynamic>.from(m['data'] as Map)
          : <String, dynamic>{},
      isRead = (m['is_read'] as bool?) ?? false,
      createdAt =
          DateTime.tryParse((m['created_at'] ?? '').toString())?.toLocal() ??
          DateTime.now();
}

/// What the user wants to be told about. The database also checks these
/// (see push_notification() in the SQL file), so a switched-off category is never created.
class NotificationPrefs {
  final bool enabled, chat, bookings, enquiries, listings, payments, sound;
  const NotificationPrefs({
    this.enabled = true,
    this.chat = true,
    this.bookings = true,
    this.enquiries = true,
    this.listings = true,
    this.payments = true,
    this.sound = true,
  });

  factory NotificationPrefs.fromMap(Map<String, dynamic>? m) {
    bool b(String k) => (m?[k] as bool?) ?? true;
    return NotificationPrefs(
      enabled: b('enabled'),
      chat: b('chat'),
      bookings: b('bookings'),
      enquiries: b('enquiries'),
      listings: b('listings'),
      payments: b('payments'),
      sound: b('sound'),
    );
  }

  NotificationPrefs copyWith({
    bool? enabled,
    bool? chat,
    bool? bookings,
    bool? enquiries,
    bool? listings,
    bool? payments,
    bool? sound,
  }) => NotificationPrefs(
    enabled: enabled ?? this.enabled,
    chat: chat ?? this.chat,
    bookings: bookings ?? this.bookings,
    enquiries: enquiries ?? this.enquiries,
    listings: listings ?? this.listings,
    payments: payments ?? this.payments,
    sound: sound ?? this.sound,
  );

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'chat': chat,
    'bookings': bookings,
    'enquiries': enquiries,
    'listings': listings,
    'payments': payments,
    'sound': sound,
  };
}

// ---------------------------------------------------------------------------
// Service
// ---------------------------------------------------------------------------
class NotificationService {
  NotificationService._();
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw const AuthException('Please sign in first');
    return id;
  }

  static Future<T> _run<T>(Future<T> Function() job) async {
    try {
      return await job().timeout(const Duration(seconds: 30));
    } on sb.PostgrestException catch (e) {
      throw AuthException(e.message);
    } on TimeoutException {
      throw const AuthException(
        'The server took too long. Check your connection.',
      );
    }
  }

  /// Live list (newest first). Emits again whenever a row is added or changed.
  static Stream<List<AppNotification>> stream() => _db
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', _uid)
      .order('created_at', ascending: false)
      .limit(100)
      .map((rows) => rows.map(AppNotification.fromMap).toList());

  static Future<void> markRead(String id) => _run(() async {
    await _db.from('notifications').update({'is_read': true}).eq('id', id);
    await LiveHub.refreshCounts();
  });

  static Future<void> markAllRead() => _run(() async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', _uid)
        .eq('is_read', false);
    await LiveHub.refreshCounts();
  });

  static Future<void> delete(String id) => _run(() async {
    await _db.from('notifications').delete().eq('id', id);
    await LiveHub.refreshCounts();
  });

  static Future<void> clearAll() => _run(() async {
    await _db.from('notifications').delete().eq('user_id', _uid);
    await LiveHub.refreshCounts();
  });

  static Future<int> unreadCount() async {
    try {
      final r = await _db.rpc('unread_notification_count');
      return (r as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // ----- settings -----
  static Future<NotificationPrefs> loadPrefs() => _run(() async {
    final row = await _db
        .from('notification_settings')
        .select()
        .eq('user_id', _uid)
        .maybeSingle();
    return NotificationPrefs.fromMap(row);
  });

  static Future<void> savePrefs(NotificationPrefs p) => _run(() async {
    await _db.from('notification_settings').upsert({
      'user_id': _uid,
      ...p.toMap(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
    LiveHub.prefs = p;
  });
}

// ---------------------------------------------------------------------------
// Live hub: one realtime connection for the whole signed-in session.
//  - new notification -> banner + sound + badge
//  - new chat message  -> chat badge + refreshes the chat list
//  - landlord data changed -> dashboard numbers reload
// ---------------------------------------------------------------------------
class LiveHub {
  LiveHub._();
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static final ValueNotifier<int> unreadNotifications = ValueNotifier(0);
  static final ValueNotifier<int> unreadChats = ValueNotifier(0);

  /// Bumped on every chat message event; chat screens listen and reload.
  static final ValueNotifier<int> chatTick = ValueNotifier(0);

  /// Bumped when bookings / enquiries / listings change; dashboards reload.
  static final ValueNotifier<int> dataTick = ValueNotifier(0);

  /// The chat the user is looking at right now (no banner for that one).
  static String? openConversationId;

  static NotificationPrefs prefs = const NotificationPrefs();

  static sb.RealtimeChannel? _channel;
  static String? _uid;
  static Timer? _debounce;

  static Future<void> start() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    if (_uid == uid && _channel != null) return; // already running
    await stop();
    _uid = uid;

    try {
      prefs = await NotificationService.loadPrefs();
    } catch (_) {}
    PushService.register(); // phone notifications while the app is closed
    await refreshCounts();

    sb.PostgresChangeFilter mine(String col) => sb.PostgresChangeFilter(
      type: sb.PostgresChangeFilterType.eq,
      column: col,
      value: uid,
    );

    _channel = _db
        .channel('live-$uid')
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: mine('user_id'),
          callback: _onNotification,
        )
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          callback: (_) {
            chatTick.value++;
            _later(refreshCounts);
          },
        )
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.all,
          schema: 'public',
          table: 'properties',
          filter: mine('landlord_id'),
          callback: (_) => _later(() => dataTick.value++),
        )
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.all,
          schema: 'public',
          table: 'bookings',
          callback: (_) => _later(() => dataTick.value++),
        )
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.all,
          schema: 'public',
          table: 'enquiries',
          callback: (_) => _later(() => dataTick.value++),
        )
        .subscribe();
  }

  static Future<void> stop() async {
    _debounce?.cancel();
    final ch = _channel;
    _channel = null;
    _uid = null;
    unreadNotifications.value = 0;
    unreadChats.value = 0;
    if (ch != null) {
      try {
        await _db.removeChannel(ch);
      } catch (_) {}
    }
  }

  /// Several events can arrive together (e.g. one booking touching 3 tables).
  static void _later(VoidCallback f) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), f);
  }

  static Future<void> refreshCounts() async {
    unreadNotifications.value = await NotificationService.unreadCount();
    try {
      final r = await _db.rpc('unread_chat_count');
      unreadChats.value = (r as num?)?.toInt() ?? 0;
    } catch (_) {}
  }

  static void _onNotification(sb.PostgresChangePayload payload) {
    final n = AppNotification.fromMap(payload.newRecord);
    unreadNotifications.value++;

    // You are already reading this chat: no banner, mark it read right away.
    final cid = n.data['conversation_id']?.toString();
    if (cid != null && cid == openConversationId) {
      NotificationService.markRead(n.id).catchError((_) {});
      return;
    }
    if (!prefs.enabled) return;
    if (prefs.sound) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.mediumImpact();
    }
    final m = appMessenger.currentState;
    if (m == null) return;
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                n.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (n.body.isNotEmpty)
                Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
          action: SnackBarAction(
            label: 'VIEW',
            onPressed: () => openNotificationTarget(n),
          ),
        ),
      );
  }
}

/// Set by chat_pages.dart so this file does not import it (avoids a cycle).
Future<void> Function(String conversationId)? openChatById;

/// Set by notification_targets.dart (same reason).
Future<void> Function(String bookingId)? openBookingById;
Future<void> Function(String propertyId)? openPropertyById;

/// What happens when a notification is tapped: it opens the thing it is about
/// (chat, booking, listing) and is removed from the Alerts list.
Future<void> openNotificationTarget(AppNotification n) async {
  // It has been "used", so take it off the list first. A failed delete must
  // never stop the screen from opening.
  try {
    await NotificationService.delete(n.id);
  } catch (_) {}

  final cid = n.data['conversation_id']?.toString();
  final bid = n.data['booking_id']?.toString();
  final pid = n.data['property_id']?.toString();
  try {
    if (cid != null && cid.isNotEmpty && n.category == 'chat') {
      await openChatById?.call(cid);
    } else if (bid != null && bid.isNotEmpty) {
      await openBookingById?.call(bid);
    } else if (pid != null && pid.isNotEmpty) {
      await openPropertyById?.call(pid);
    } else if (cid != null && cid.isNotEmpty) {
      await openChatById?.call(cid);
    }
  } catch (_) {
    appMessenger.currentState?.showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Could not open this notification'),
      ),
    );
  }
}
