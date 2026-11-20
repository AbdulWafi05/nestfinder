import 'dart:async';

import 'package:flutter/material.dart';

import 'auth_service.dart' show AuthException;
import 'home_pages.dart' show toast;
import 'notification_service.dart';
import 'push_service.dart';
import 'theme.dart';
import 'ui_bits.dart';

IconData _icon(String c) => switch (c) {
  'chat' => Icons.chat_bubble_rounded,
  'bookings' => Icons.event_available_rounded,
  'enquiries' => Icons.mark_email_unread_rounded,
  'listings' => Icons.apartment_rounded,
  'payments' => Icons.payments_rounded,
  _ => Icons.notifications_rounded,
};

Color _color(String c) => switch (c) {
  'chat' => kPrimary,
  'bookings' => const Color(0xFF16A34A),
  'enquiries' => const Color(0xFFD97706),
  'listings' => const Color(0xFF6B3FA0),
  'payments' => const Color(0xFF0E7C86),
  _ => kMuted,
};

String _ago(DateTime d) {
  final s = DateTime.now().difference(d);
  if (s.inMinutes < 1) return 'just now';
  if (s.inMinutes < 60) return '${s.inMinutes}m ago';
  if (s.inHours < 24) return '${s.inHours}h ago';
  if (s.inDays < 7) return '${s.inDays}d ago';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

// ===========================================================================
// The "Alerts" tab: live list of notifications
// ===========================================================================
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  StreamSubscription<List<AppNotification>>? _sub;
  List<AppNotification> _items = [];
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    try {
      _sub = NotificationService.stream().listen(
        (rows) {
          if (mounted) {
            setState(() {
              _items = rows;
              _loaded = true;
              _error = null;
            });
          }
          LiveHub.refreshCounts();
        },
        onError: (_) {
          if (mounted) {
            setState(() {
              _loaded = true;
              _error = 'Could not load notifications';
            });
          }
        },
      );
    } on AuthException catch (e) {
      _loaded = true;
      _error = e.message;
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _guard(Future<void> Function() job) async {
    try {
      await job();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((n) => !n.isRead).length;
    return PageBody(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
            child: Row(
              children: [
                Expanded(child: Text('Notifications', style: kHead)),
                if (unread > 0)
                  TextButton(
                    onPressed: () => _guard(NotificationService.markAllRead),
                    child: const Text('Mark all read'),
                  ),
                IconButton(
                  tooltip: 'Notification settings',
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const NotificationSettingsPage(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(_error!))
                : _items.isEmpty
                ? const EmptyState(
                    Icons.notifications_none_rounded,
                    'No notifications yet',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(top: 8, bottom: 24),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, indent: 72, color: context.line),
                    itemBuilder: (_, i) {
                      final n = _items[i];
                      return Dismissible(
                        key: ValueKey(n.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.white,
                          ),
                        ),
                        onDismissed: (_) => _guard(
                          () => NotificationService.delete(n.id),
                        ),
                        child: ListTile(
                          tileColor: n.isRead
                              ? null
                              : kPrimary.withAlpha(
                                  context.isDark ? 40 : 14,
                                ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: _color(n.category).withAlpha(30),
                            child: Icon(
                              _icon(n.category),
                              color: _color(n.category),
                              size: 20,
                            ),
                          ),
                          title: Text(
                            n.title,
                            style: TextStyle(
                              fontWeight: n.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            n.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _ago(n.createdAt),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: kMuted,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: kMuted,
                                ),
                                onPressed: () => _guard(
                                  () => NotificationService.delete(n.id),
                                ),
                              ),
                            ],
                          ),
                          onTap: () => openNotificationTarget(n),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ===========================================================================
// Notification settings
// ===========================================================================
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});
  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  NotificationPrefs _p = LiveHub.prefs;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await NotificationService.loadPrefs();
      LiveHub.prefs = p;
      if (mounted) {
        setState(() {
          _p = p;
          _error = null;
        });
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Applies the change on screen first, saves it, and puts it back if saving fails.
  Future<void> _set(NotificationPrefs next) async {
    final old = _p;
    setState(() => _p = next);
    try {
      await NotificationService.savePrefs(next);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _p = old);
      toast(context, e.message);
    }
  }

  Widget _sw(
    IconData icon,
    String title,
    String sub,
    bool value,
    NotificationPrefs Function(bool) change, {
    bool needsMaster = true,
  }) => SwitchListTile(
    secondary: Icon(icon, color: context.accent),
    title: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
    ),
    subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
    value: value,
    onChanged: needsMaster && !_p.enabled ? null : (v) => _set(change(v)),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notification settings')),
    body: PageBody(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorState(_error!, _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                const SectionLabel('GENERAL'),
                MenuGroup(
                  children: [
                    _sw(
                      Icons.notifications_active_outlined,
                      'Notifications',
                      'Turn everything on or off',
                      _p.enabled,
                      (v) => _p.copyWith(enabled: v),
                      needsMaster: false,
                    ),
                    _sw(
                      Icons.volume_up_outlined,
                      'Sound and vibration',
                      'Play a sound when one arrives while the app is open',
                      _p.sound,
                      (v) => _p.copyWith(sound: v),
                    ),
                  ],
                ),
                const SectionLabel('TELL ME ABOUT'),
                MenuGroup(
                  children: [
                    _sw(
                      Icons.chat_bubble_outline_rounded,
                      'Chat messages',
                      'New messages, photos and videos',
                      _p.chat,
                      (v) => _p.copyWith(chat: v),
                    ),
                    _sw(
                      Icons.event_available_outlined,
                      'Bookings',
                      'New and cancelled bookings',
                      _p.bookings,
                      (v) => _p.copyWith(bookings: v),
                    ),
                    _sw(
                      Icons.payments_outlined,
                      'Payments',
                      'Payment received and receipts',
                      _p.payments,
                      (v) => _p.copyWith(payments: v),
                    ),
                    _sw(
                      Icons.apartment_outlined,
                      'Listing updates',
                      'When a listing is approved or rejected',
                      _p.listings,
                      (v) => _p.copyWith(listings: v),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
                  child: Text(
                    PushService.enabled
                        ? 'Alerts also arrive as phone notifications when the app is closed.'
                        : 'Notifications appear instantly while the app is open. '
                              'Phone notifications while the app is closed are not switched on for this build.',
                    style: const TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
                  ),
                ),
              ],
            ),
    ),
  );
}
