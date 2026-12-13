import 'package:flutter/material.dart';

import 'address_pages.dart';
import 'auth_pages.dart';
import 'auth_service.dart';
import 'campuses.dart';
import 'dialogs.dart';
import 'favorites_page.dart';
import 'history_page.dart';
import 'home_pages.dart' show toast, logout;
import 'mfa_pages.dart' show TwoStepPage;
import 'mfa_service.dart';
import 'motion.dart';
import 'housemate_pages.dart';
import 'notification_pages.dart';
import 'notification_service.dart' show LiveHub;
import 'payment_pages.dart';
import 'profile_service.dart';
import 'settings.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';
import 'validators.dart';

// ======================= Profile hub (the Profile tab) =======================
// Layout follows the marketplace-style "My account" screen:
//   header (title + settings gear) -> avatar/name -> one section per role
//   customer -> Buying only    landlord -> Selling only    admin -> header only
class ProfilePage extends StatefulWidget {
  final AppUser user;
  const ProfilePage(this.user, {super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _name = '';

  @override
  void initState() {
    super.initState();
    _loadName();
  }

  Future<void> _loadName() async {
    try {
      final p = await ProfileService.loadProfile();
      if (mounted) setState(() => _name = p.fullName.trim());
    } on AuthException {
      // Keep showing the username.
    }
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _loadName();
  }

  Widget _avatar(String initial) => SizedBox(
    width: 96,
    height: 100,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: kPrimary,
          child: Text(
            initial,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          child: Material(
            color: context.soft,
            shape: StadiumBorder(side: BorderSide(color: context.line)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => _open(EditProfilePage(widget.user)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Text(
                  context.tr('edit_profile'),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// Single tab label with the underline, like the Selling | Buying strip.
  Widget _tabStrip(String label) => Container(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.line)),
    ),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.accent, width: 3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: context.accent,
        ),
      ),
    ),
  );

  // Customers only: Buying.
  List<Widget> _buying() => [
    _tabStrip(context.tr('tab_buying')),
    const SizedBox(height: 16),
    MenuGroup(
      children: [
        MenuTile(
          icon: Icons.receipt_long_outlined,
          title: context.tr('my_purchases'),
          subtitle: context.tr('history_sub'),
          onTap: () => _open(const HistoryPage()),
        ),
        MenuTile(
          icon: Icons.favorite_border_rounded,
          title: context.tr('my_likes'),
          subtitle: context.tr('favourites_sub'),
          onTap: () => _open(const FavoritesPage()),
        ),
        MenuTile(
          icon: Icons.diversity_3_outlined,
          title: 'Housemate preferences',
          subtitle: 'Used for your match score on listings',
          onTap: () => _open(const HousematePrefsPage()),
        ),
      ],
    ),
  ];

  // Landlords only: Selling.
  List<Widget> _selling() => [
    _tabStrip(context.tr('tab_selling')),
    const SizedBox(height: 16),
    MenuGroup(
      children: [
        MenuTile(
          icon: Icons.sell_outlined,
          title: context.tr('my_sales'),
          subtitle: context.tr('sales_sub'),
          onTap: () => _open(const HistoryPage(seller: true)),
        ),
        MenuTile(
          icon: Icons.insights_rounded,
          title: context.tr('insights'),
          onTap: () => _open(const InsightsPage()),
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final name = _name.isNotEmpty ? _name : user.username;
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();

    return PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          // Header: title on the left, only a settings gear on the right
          // (no cart or chat icons).
          Row(
            children: [
              Expanded(child: Text(context.tr('my_account'), style: kHead)),
              IconButton(
                tooltip: context.tr('settings_title'),
                icon: const Icon(Icons.settings_outlined, size: 26),
                onPressed: () => _open(SettingsHubPage(user)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _avatar(initial),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: kHead,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kMuted),
                    ),
                    const SizedBox(height: 8),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        Icons.verified_user_rounded,
                        size: 16,
                        color: context.accent,
                      ),
                      label: Text(
                        context.trn('role_account', {'role': user.role.label}),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (user.role == Role.customer) ..._buying(),
          if (user.role == Role.landlord) ..._selling(),
        ],
      ),
    );
  }
}

// ======================= Settings hub (the gear icon) =======================
class SettingsHubPage extends StatelessWidget {
  final AppUser user;
  const SettingsHubPage(this.user, {super.key});

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  Future<void> _pickLanguage(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: ListenableBuilder(
        listenable: settings,
        builder: (ctx, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (code, key) in [('en', 'lang_en'), ('ms', 'lang_ms')])
              ListTile(
                title: Text(ctx.tr(key)),
                trailing: settings.lang == code
                    ? Icon(Icons.check_rounded, color: ctx.accent)
                    : null,
                onTap: () {
                  settings.setLang(code);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (ctx, _) => Scaffold(
      appBar: AppBar(title: Text(ctx.tr('settings_title'))),
      body: PageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            SectionLabel(ctx.tr('sec_account')),
            MenuGroup(
              children: [
                MenuTile(
                  icon: Icons.badge_outlined,
                  title: ctx.tr('edit_profile'),
                  onTap: () => _push(ctx, EditProfilePage(user)),
                ),
                MenuTile(
                  icon: Icons.lock_outline_rounded,
                  title: ctx.tr('login_security'),
                  onTap: () => _push(ctx, const LoginSecurityPage()),
                ),
                MenuTile(
                  icon: Icons.privacy_tip_outlined,
                  title: ctx.tr('data_privacy'),
                  onTap: () => _push(ctx, DataPrivacyPage(user)),
                ),
              ],
            ),
            SectionLabel(ctx.tr('st_prefs')),
            MenuGroup(
              children: [
                if (user.role != Role.admin)
                  MenuTile(
                    icon: Icons.notifications_active_outlined,
                    title: 'Notifications',
                    subtitle: 'Alerts, sounds and what to be told about',
                    onTap: () => _push(ctx, const NotificationSettingsPage()),
                  ),
                if (user.role == Role.customer)
                  MenuTile(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Payment methods',
                    subtitle: 'Saved cards, online banking, e-wallet',
                    onTap: () => _push(ctx, const PaymentSettingsPage()),
                  ),
                if (user.role != Role.admin)
                  MenuTile(
                    icon: Icons.location_on_outlined,
                    title: ctx.tr('my_addresses'),
                    onTap: () => _push(ctx, const AddressesPage()),
                  ),
                MenuTile(
                  icon: Icons.translate_rounded,
                  title: ctx.tr('language'),
                  subtitle: ctx.tr(settings.lang == 'ms' ? 'lang_ms' : 'lang_en'),
                  onTap: () => _pickLanguage(ctx),
                ),
                SwitchListTile(
                  secondary: Icon(Icons.dark_mode_outlined, color: ctx.accent),
                  title: Text(
                    ctx.tr('dark_mode'),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  value: settings.mode == ThemeMode.dark,
                  onChanged: (v) => settings.setMode(v ? ThemeMode.dark : ThemeMode.light),
                ),
                MenuTile(
                  icon: Icons.help_outline_rounded,
                  title: ctx.tr('faq'),
                  subtitle: ctx.tr('faq_sub'),
                  onTap: () => _push(ctx, const FaqPage()),
                ),
              ],
            ),
            const SizedBox(height: 22),
            MenuGroup(
              children: [
                MenuTile(
                  icon: Icons.logout_rounded,
                  title: ctx.tr('logout'),
                  danger: true,
                  onTap: () => logout(ctx),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

// ======================= Login and security =======================
class LoginSecurityPage extends StatelessWidget {
  const LoginSecurityPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('login_security'))),
    body: PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          MenuGroup(
            children: [
              MenuTile(
                icon: Icons.lock_outline_rounded,
                title: context.tr('change_password'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ChangePasswordPage()),
                ),
              ),
              MenuTile(
                icon: Icons.verified_user_outlined,
                title: context.tr('mfa_title'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TwoStepPage()),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

// ======================= Data & Privacy Settings =======================
class DataPrivacyPage extends StatelessWidget {
  final AppUser user;
  const DataPrivacyPage(this.user, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('data_privacy'))),
    body: PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          MenuGroup(
            children: [
              MenuTile(
                icon: Icons.manage_accounts_outlined,
                title: context.tr('deact_del_title'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => DeactivateDeletePage(user)),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

// ======================= Deactivate or delete account =======================
class DeactivateDeletePage extends StatefulWidget {
  final AppUser user;
  const DeactivateDeletePage(this.user, {super.key});
  @override
  State<DeactivateDeletePage> createState() => _DeactivateDeletePageState();
}

class _DeactivateDeletePageState extends State<DeactivateDeletePage> {
  String? _choice; // 'deactivate' | 'delete'
  bool _busy = false;

  void _toLogin() => Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginPage()),
    (_) => false,
  );

  Future<void> _continue() async {
    if (_choice == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _DeleteDialog(),
      );
      if (ok != true || !mounted) return;
      toast(context, context.tr('deleted'));
      _toLogin();
    } else if (_choice == 'deactivate') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ctx.tr('deact_confirm_title')),
          content: Text(ctx.tr('deact_confirm_body')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(ctx.tr('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(ctx.tr('deact_btn')),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      setState(() => _busy = true);
      try {
        await ProfileService.deactivateAccount();
        if (!mounted) return;
        toast(context, context.tr('deactivated'));
        _toLogin();
      } on AuthException catch (e) {
        if (mounted) toast(context, e.message);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  Widget _option(String id, String title, String body, {bool danger = false}) {
    final selected = _choice == id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: context.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? (danger ? Colors.red : context.accent) : context.line,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: InkWell(
          onTap: _busy ? null : () => setState(() => _choice = id),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: danger ? Colors.red : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(body, style: const TextStyle(fontSize: 13, height: 1.45)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: selected ? (danger ? Colors.red : context.accent) : kMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('deact_del_title'))),
    body: PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          SectionLabel(context.tr('ep_account')),
          Row(
            children: [
              const Icon(Icons.person_outline_rounded, color: kMuted),
              const SizedBox(width: 12),
              Text(widget.user.username),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.mail_outline_rounded, color: kMuted),
              const SizedBox(width: 12),
              Expanded(child: Text(widget.user.email)),
            ],
          ),
          const SizedBox(height: 22),
          _option('deactivate', context.tr('deact_title'), context.tr('deact_body')),
          _option('delete', context.tr('delete_account'), context.tr('del_body2'), danger: true),
          const SizedBox(height: 8),
          BusyButton(
            busy: _busy,
            label: context.tr('continue_btn'),
            onPressed: _choice == null ? null : _continue,
          ),
        ],
      ),
    ),
  );
}

// ======================= Landlord: Insights =======================
class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});
  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  late Future<InsightStats> _stats = ProfileService.loadInsights();
  late Future<List<Booking>> _sales = ProfileService.loadSales();

  @override
  void initState() {
    super.initState();
    LiveHub.dataTick.addListener(_reload); // a booking or listing changed
  }

  @override
  void dispose() {
    LiveHub.dataTick.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _stats = ProfileService.loadInsights();
      _sales = ProfileService.loadSales();
    });
  }

  Widget _card(BuildContext c, {required Widget child}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: c.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: c.line),
    ),
    child: child,
  );

  Widget _stat(BuildContext c, String label, String value, {String? note}) =>
      _card(
        c,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: kMuted, fontSize: 13)),
            const SizedBox(height: 6),
            Text(value, style: kHead.copyWith(color: c.accent)),
            if (note != null) ...[
              const SizedBox(height: 4),
              Text(note, style: const TextStyle(color: kMuted, fontSize: 11.5)),
            ],
          ],
        ),
      );

  /// Total sales, with the amount for each property type.
  Widget _salesCard(BuildContext c, List<Booking> rows) {
    final byType = <String, double>{};
    final count = <String, int>{};
    var total = 0.0;
    for (final b in rows) {
      final v = b.collected; // 0 for cancelled / unpaid bookings
      if (v <= 0) continue;
      final t = b.propertyType.isEmpty ? 'Other' : b.propertyType;
      byType[t] = (byType[t] ?? 0) + v;
      count[t] = (count[t] ?? 0) + 1;
      total += v;
    }
    final types = byType.keys.toList()
      ..sort((a, b) => byType[b]!.compareTo(byType[a]!));
    return _card(
      c,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            c.tr('total_sales'),
            style: const TextStyle(color: kMuted, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Text(money(total), style: kHead.copyWith(color: c.accent)),
          const SizedBox(height: 4),
          Text(
            c.tr('sales_note'),
            style: const TextStyle(color: kMuted, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Text(
            c.tr('sales_by_type'),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          if (types.isEmpty)
            Text(
              c.tr('no_sales_yet'),
              style: const TextStyle(color: kMuted, fontSize: 12.5),
            )
          else
            for (final t in types)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$t · ${count[t]} booking${count[t] == 1 ? '' : 's'}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      money(byType[t]!),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The last 7 days INCLUDING today, so a click made now is counted now.
    final today = DateTime.now();
    final from = today.subtract(const Duration(days: 6));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('insights'))),
      body: PageBody(
        child: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Text(context.tr('account_stats'), style: kHead),
              const SizedBox(height: 4),
              Text(
                context.trn('last_7_days', {
                  'from': context.date(from),
                  'to': context.date(today),
                }),
                style: const TextStyle(color: kMuted),
              ),
              const SizedBox(height: 16),
              FutureBuilder<InsightStats>(
                future: _stats,
                builder: (_, s) {
                  final loading = s.connectionState != ConnectionState.done;
                  final v = s.data;
                  String f(int? n) => loading ? '...' : '${n ?? 0}';
                  return Column(
                    children: [
                      _stat(context, context.tr('total_clicks'), f(v?.clicks)),
                      const SizedBox(height: 12),
                      _stat(
                        context,
                        context.tr('profile_visits'),
                        f(v?.visits),
                        note: s.hasError ? context.tr('insights_load_fail') : null,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<Booking>>(
                future: _sales,
                builder: (_, s) {
                  if (s.connectionState != ConnectionState.done) {
                    return _stat(context, context.tr('total_sales'), '...');
                  }
                  if (s.hasError) {
                    return _stat(
                      context,
                      context.tr('total_sales'),
                      money(0),
                      note: 'Could not load bookings',
                    );
                  }
                  return _salesCard(context, s.data ?? const []);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ======================= Delete account confirmation =======================
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();
  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _c = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ProfileService.deleteAccount();
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = _c.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      scrollable: true,
      title: Text(context.tr('delete_title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('delete_body'), style: const TextStyle(fontSize: 13, height: 1.45)),
          const SizedBox(height: 14),
          TextField(
            controller: _c,
            enabled: !_busy,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: context.tr('delete_type')),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(context.tr('cancel')),
        ),
        TextButton(
          onPressed: (_busy || !confirmed) ? null : _go,
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: _busy
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.tr('delete_btn')),
        ),
      ],
    );
  }
}

// ======================= Edit profile =======================
// Account details (public) + Business details (landlord only) + Private details.
class EditProfilePage extends StatefulWidget {
  final AppUser user;
  const EditProfilePage(this.user, {super.key});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  static const _genders = ['male', 'female', 'none'];

  final _form = GlobalKey<FormState>();
  // account details
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _bio = TextEditingController();
  String? _region;
  String? _campus; // campus name (profiles.campus), students only
  // business details (landlord)
  final _bizName = TextEditingController();
  final _bizReg = TextEditingController();
  final _bizPhone = TextEditingController();
  final _bizEmail = TextEditingController();
  final _website = TextEditingController();
  final _bizAddress = TextEditingController();
  String _hours = '';
  // private details
  final _identity = TextEditingController();
  final _home = TextEditingController();
  final _phone = TextEditingController();
  String? _gender;
  DateTime? _birthday;

  String _username = '';
  bool _loading = true, _busy = false, _dirty = false;
  String? _verifiedPhone; // E.164 number confirmed by an SMS code, if any
  bool get _biz => widget.user.role == Role.landlord;
  bool get _phoneVerified =>
      _verifiedPhone != null && toE164(_phone.text) == _verifiedPhone;

  List<TextEditingController> get _all => [
    _name, _city, _bio, _bizName, _bizReg, _bizPhone, _bizEmail,
    _website, _bizAddress, _identity, _home, _phone,
  ];

  @override
  void initState() {
    super.initState();
    _username = widget.user.username;
    _load();
  }

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await ProfileService.loadProfile();
      if (p.username.isNotEmpty) _username = p.username;
      _name.text = p.fullName;
      _city.text = p.city;
      _bio.text = p.bio;
      _region = kMyRegions.contains(p.region) ? p.region : null;
      _campus = campusByName(p.campus)?.name;
      _bizName.text = p.businessName;
      _bizReg.text = p.businessRegNo;
      _bizPhone.text = p.businessPhone;
      _bizEmail.text = p.businessEmail;
      _website.text = p.website;
      _bizAddress.text = p.businessAddress;
      _hours = p.operatingHours;
      _identity.text = p.identityNo;
      _home.text = p.address;
      _phone.text = p.phone;
      _gender = _genders.contains(p.gender) ? p.gender : null;
      _birthday = p.birthday;
      _verifiedPhone = await MfaService.verifiedPhone();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) {
      toast(context, context.tr('fix_errors'));
      return;
    }
    final phone = clean(_phone.text);
    final go = await confirmDialog(
      context,
      title: context.tr('cfm_save_profile'),
      icon: Icons.person_outline_rounded,
      confirm: context.tr('cfm_save'),
      cancel: context.tr('cancel'),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SummaryRow(context.tr('display_name'), clean(_name.text)),
          SummaryRow(context.tr('mobile_no'), phone),
          if (phone.isNotEmpty)
            SummaryRow(
              '',
              _phoneVerified ? context.tr('phone_verified') : context.tr('phone_not_verified'),
            ),
          SummaryRow(context.tr('email'), widget.user.email),
          const SizedBox(height: 8),
          Text(
            context.tr('cfm_save_profile_body'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: kMuted),
          ),
        ],
      ),
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      await ProfileService.saveProfile({
        'full_name': clean(_name.text),
        'region': _region ?? '',
        'city': clean(_city.text),
        'bio': clean(_bio.text),
        if (!_biz) 'campus': _campus ?? '',
        'identity_no': clean(_identity.text),
        'address': clean(_home.text),
        'phone': phone,
        'gender': _gender ?? '',
        'birthday': _birthday == null ? null : isoDate(_birthday!),
        if (_biz) ...{
          'business_name': clean(_bizName.text),
          'business_reg_no': clean(_bizReg.text),
          'business_phone': clean(_bizPhone.text),
          'business_email': clean(_bizEmail.text),
          'website': clean(_website.text),
          'business_address': clean(_bizAddress.text),
          'operating_hours': _hours,
        },
      });
      if (!_biz) CampusState.set(campusByName(_campus)); // map updates at once
      if (!mounted) return;
      _dirty = false;
      toast(context, context.tr('profile_saved'));
      Navigator.of(context).pop();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- helpers ----------
  String? _optPhone(String? v) =>
      vPhone(v, required: false) == null ? null : context.tr('invalid_phone');

  String? _optEmail(String? v) =>
      vEmailOptional(v) == null ? null : context.tr('invalid_email');

  /// Starts the SMS check for the number in the field.
  Widget _phoneStatus() {
    final empty = clean(_phone.text).isEmpty;
    final Widget child;
    if (empty) {
      child = const SizedBox(key: ValueKey('none'), width: double.infinity);
    } else if (_phoneVerified) {
      child = Row(
        key: const ValueKey('ok'),
        children: [
          const Icon(Icons.verified_rounded, size: 17, color: Color(0xFF16A34A)),
          const SizedBox(width: 6),
          Text(
            context.tr('phone_verified'),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF16A34A),
            ),
          ),
        ],
      );
    } else {
      // SMS verification is switched off (no phone MFA), so no "Verify" prompt.
      child = const SizedBox(key: ValueKey('plain'), width: double.infinity);
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Padding(
          padding: EdgeInsets.only(top: empty ? 0 : 6, left: 4),
          child: child,
        ),
      ),
    );
  }

  Widget _head(IconData noteIcon, String title, String note) => Padding(
    padding: const EdgeInsets.only(top: 26, bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: kSub.copyWith(fontSize: 18)),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(noteIcon, size: 16, color: kMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(note, style: const TextStyle(fontSize: 12.5, color: kMuted)),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _gap() => const SizedBox(height: 10);

  Widget _picker(String label, String value, VoidCallback onTap, {IconData? icon}) => InkWell(
    onTap: onTap,
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: Icon(icon ?? Icons.chevron_right_rounded, size: 20),
      ),
      child: Text(
        value.isEmpty ? context.tr('choose') : value,
        style: TextStyle(
          fontSize: 14,
          color: value.isEmpty ? kMuted : Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );

  Future<void> _pickHours() async {
    final open = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: context.tr('hours_open'),
    );
    if (open == null || !mounted) return;
    final close = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
      helpText: context.tr('hours_close'),
    );
    if (close == null || !mounted) return;
    String f(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => _hours = '${f(open)} - ${f(close)}');
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 20, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (d != null) setState(() => _birthday = d);
  }

  String _fmtBirthday(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    dirty: _dirty && !_busy,
    child: Scaffold(
    appBar: AppBar(title: Text(context.tr('edit_profile'))),
    body: PageBody(
      child: _loading
          ? const SkeletonForm(fields: 7)
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                    child: Form(
                      key: _form,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      onChanged: () {
                        if (!_dirty) setState(() => _dirty = true);
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ===== Account details (public) =====
                          _head(Icons.visibility_outlined, context.tr('ep_account'),
                              context.tr('ep_account_note')),
                          TextFormField(
                            initialValue: _username,
                            enabled: false,
                            decoration: InputDecoration(
                              labelText: context.tr('username'),
                              helperText: context.tr('username_locked'),
                            ),
                          ),
                          _gap(),
                          TextFormField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            maxLength: 60,
                            validator: (v) {
                              final s = clean(v);
                              if (s.isEmpty) return null;
                              if (s.length < 2) return context.tr('name_short');
                              return vName(s);
                            },
                            decoration: InputDecoration(
 counterText: '',labelText: context.tr('display_name')),
                          ),
                          _gap(),
                          TextFormField(
                            initialValue: 'Malaysia',
                            enabled: false,
                            decoration: InputDecoration(labelText: context.tr('marketplace')),
                          ),
                          _gap(),
                          DropdownButtonFormField<String>(
                            // ignore: deprecated_member_use
                            value: _region,
                            isExpanded: true,
                            decoration: InputDecoration(labelText: context.tr('region_opt')),
                            items: [
                              for (final r in kMyRegions)
                                DropdownMenuItem(value: r, child: Text(r)),
                            ],
                            onChanged: (v) => setState(() => _region = v),
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          _gap(),
                          TextFormField(
                            controller: _city,
                            textCapitalization: TextCapitalization.words,
                            maxLength: 60,
                            validator: (v) => vLength(v, max: 60, what: 'City'),
                            decoration: InputDecoration(
 counterText: '',labelText: context.tr('city_opt')),
                          ),
                          if (!_biz) ...[
                            _gap(),
                            DropdownButtonFormField<String>(
                              // ignore: deprecated_member_use
                              value: _campus,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: context.tr('campus_field'),
                                helperText: context.tr('campus_hint'),
                                helperMaxLines: 2,
                              ),
                              items: [
                                for (final c in kCampuses)
                                  DropdownMenuItem(
                                    value: c.name,
                                    child: Text(c.name),
                                  ),
                              ],
                              onChanged: (v) => setState(() => _campus = v),
                              style: TextStyle(
                                fontSize: 14,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                          _gap(),
                          TextFormField(
                            controller: _bio,
                            minLines: 3,
                            maxLines: 5,
                            maxLength: 300,
                            decoration: InputDecoration(
                              labelText: context.tr('bio'),
                              hintText: context.tr('bio_hint'),
                            ),
                          ),

                          // ===== Business details (landlord only) =====
                          if (_biz) ...[
                            _head(Icons.storefront_outlined, context.tr('ep_business'),
                                context.tr('ep_business_note')),
                            TextFormField(
                              controller: _bizName,
                              textCapitalization: TextCapitalization.words,
                              maxLength: 80,
                              validator: (v) => vName(v, required: false, what: 'Company name'),
                              decoration: InputDecoration(
 counterText: '',labelText: context.tr('company_name')),
                            ),
                            _gap(),
                            TextFormField(
                              controller: _bizReg,
                              maxLength: 30,
                              validator: (v) => vRegNo(v, required: false),
                              decoration: InputDecoration(
 counterText: '',labelText: context.tr('reg_no')),
                            ),
                            _gap(),
                            TextFormField(
                              controller: _bizPhone,
                              keyboardType: TextInputType.phone,
                              validator: _optPhone,
                              decoration: InputDecoration(
                                labelText: context.tr('contact_no'),
                                prefixText: '+60  ',
                              ),
                            ),
                            _gap(),
                            TextFormField(
                              controller: _bizEmail,
                              keyboardType: TextInputType.emailAddress,
                              validator: _optEmail,
                              decoration: InputDecoration(labelText: context.tr('biz_email')),
                            ),
                            _gap(),
                            TextFormField(
                              controller: _website,
                              keyboardType: TextInputType.url,
                              maxLength: 120,
                              validator: vUrlOptional,
                              decoration: InputDecoration(labelText: context.tr('website')),
                            ),
                            _gap(),
                            TextFormField(
                              controller: _bizAddress,
                              minLines: 2,
                              maxLines: 3,
                              maxLength: 200,
                              validator: (v) => vLength(v, max: 200, what: 'Address'),
                              decoration: InputDecoration(labelText: context.tr('biz_address')),
                            ),
                            _gap(),
                            _picker(context.tr('op_hours'), _hours, _pickHours),
                          ],

                          // ===== Private details (everyone) =====
                          _head(Icons.lock_outline_rounded, context.tr('ep_private'),
                              context.tr('ep_private_note')),
                          TextFormField(
                            controller: _identity,
                            maxLength: 20,
                            validator: vIdentityOptional,
                            decoration: InputDecoration(
 counterText: '',labelText: context.tr('identity_no')),
                          ),
                          _gap(),
                          TextFormField(
                            controller: _home,
                            minLines: 1,
                            maxLines: 3,
                            maxLength: 200,
                            validator: (v) => vLength(v, max: 200, what: 'Address'),
                            decoration: InputDecoration(labelText: context.tr('home_address')),
                          ),
                          _gap(),
                          TextFormField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            maxLength: 20,
                            validator: _optPhone,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
 counterText: '',labelText: context.tr('mobile_no')),
                          ),
                          _phoneStatus(),
                          _gap(),
                          TextFormField(
                            initialValue: widget.user.email,
                            enabled: false,
                            decoration: InputDecoration(
                              labelText: context.tr('email'),
                              helperText: context.tr('email_locked'),
                            ),
                          ),
                          _gap(),
                          DropdownButtonFormField<String>(
                            // ignore: deprecated_member_use
                            value: _gender,
                            isExpanded: true,
                            decoration: InputDecoration(labelText: context.tr('gender')),
                            items: [
                              for (final g in _genders)
                                DropdownMenuItem(value: g, child: Text(context.tr('g_$g'))),
                            ],
                            onChanged: (v) => setState(() => _gender = v),
                            style: TextStyle(
                              fontSize: 14,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          _gap(),
                          _picker(
                            context.tr('birthday'),
                            _birthday == null ? '' : _fmtBirthday(_birthday!),
                            _pickBirthday,
                            icon: Icons.calendar_today_outlined,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: BusyButton(busy: _busy, label: context.tr('done'), onPressed: _save),
                ),
              ],
            ),
    ),
    ),
  );
}

// ======================= Change password =======================
class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});
  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _form = GlobalKey<FormState>();
  final _cur = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  final bool _needCurrent = ProfileService.hasPasswordLogin;
  bool _busy = false, _dirty = false;

  @override
  void dispose() {
    _cur.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  String? _vNew(String? v) {
    final s = v ?? '';
    if (!hasLen(s)) return context.tr('pw_len');
    if (!hasCase(s)) return context.tr('pw_case');
    if (!hasNum(s)) return context.tr('pw_num');
    if (s.length > 72) return 'Max 72';
    if (_needCurrent && s == _cur.text) return context.tr('pw_same_as_old');
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final go = await confirmDialog(
      context,
      title: context.tr('cfm_change_pw'),
      icon: Icons.lock_outline_rounded,
      confirm: context.tr('cfm_save'),
      cancel: context.tr('cancel'),
      body: Text(
        context.tr('cfm_change_pw_body'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, height: 1.45),
      ),
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      await ProfileService.changePassword(
        current: _needCurrent ? _cur.text : null,
        next: _pw.text,
      );
      if (!mounted) return;
      _dirty = false;
      toast(context, context.tr('pw_changed'));
      Navigator.of(context).pop();
    } on AuthException catch (e) {
      if (mounted) {
        toast(context, e.message == 'WRONG_CURRENT' ? context.tr('pw_wrong_current') : e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _req(bool ok, String text) => RequirementLine(ok, text);

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    dirty: _dirty && !_busy,
    child: Scaffold(
    appBar: AppBar(title: Text(context.tr('change_password'))),
    body: PageBody(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        child: Form(
          key: _form,
          onChanged: () {
            if (!_dirty) setState(() => _dirty = true);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_needCurrent)
                UField(
                  controller: _cur,
                  hint: context.tr('current_password'),
                  secret: true,
                  maxLength: 72,
                  validator: (v) =>
                      (v == null || v.isEmpty) ? context.tr('pw_enter_current') : null,
                )
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    context.tr('pw_social_note'),
                    style: const TextStyle(fontSize: 12.5, height: 1.45, color: kMuted),
                  ),
                ),
              const SizedBox(height: 6),
              UField(
                controller: _pw,
                hint: context.tr('new_password'),
                secret: true,
                maxLength: 72,
                validator: _vNew,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              StrengthMeter(_pw.text),
              const SizedBox(height: 6),
              UField(
                controller: _pw2,
                hint: context.tr('confirm_password'),
                secret: true,
                maxLength: 72,
                validator: (v) => v == _pw.text ? null : context.tr('pw_mismatch'),
              ),
              const SizedBox(height: 22),
              Text(
                context.tr('pw_must_have'),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _req(hasLen(_pw.text), context.tr('pw_len')),
              _req(hasCase(_pw.text), context.tr('pw_case')),
              _req(hasNum(_pw.text), context.tr('pw_num')),
              const SizedBox(height: 18),
              BusyButton(busy: _busy, label: context.tr('save'), onPressed: _save),
            ],
          ),
        ),
      ),
    ),
    ),
  );
}

// ======================= FAQ =======================
class FaqPage extends StatefulWidget {
  const FaqPage({super.key});
  @override
  State<FaqPage> createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  static const _ids = [1, 2, 3, 4, 5, 6, 7];
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final items = _ids.where((i) {
      if (q.isEmpty) return true;
      return context.tr('faq_q$i').toLowerCase().contains(q) ||
          context.tr('faq_a$i').toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('faq'))),
      body: PageBody(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: SearchField(
                controller: _q,
                hint: context.tr('faq_search'),
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? EmptyState(Icons.search_off_rounded, context.tr('faq_none'))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: [
                        for (final i in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: context.card,
                              clipBehavior: Clip.antiAlias,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(color: context.line),
                              ),
                              child: ExpansionTile(
                                shape: const Border(),
                                collapsedShape: const Border(),
                                title: Text(
                                  context.tr('faq_q$i'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                children: [
                                  Text(
                                    context.tr('faq_a$i'),
                                    style: const TextStyle(fontSize: 13, height: 1.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
