import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import 'admin_pages.dart';
import 'auth_pages.dart';
import 'auth_service.dart';
import 'chat_pages.dart';
import 'dialogs.dart';
import 'landlord_listing_pages.dart';
import 'landlord_listing_service.dart';
import 'notification_pages.dart';
import 'notification_targets.dart' show registerNotificationOpeners;
import 'push_service.dart';
import 'notification_service.dart';
import 'rental_service.dart';
import 'profile_pages.dart';
import 'profile_service.dart';
import 'search_page.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

void toast(BuildContext c, String m) => ScaffoldMessenger.of(
  c,
).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

/// RBAC entry point: after login the user's role decides which home they see.
void goHome(BuildContext context, AppUser u) =>
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => RoleHome(u),
        transitionsBuilder:
            (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ),
      (_) => false,
    );

Future<void> logout(BuildContext context, {bool confirm = true}) async {
  if (confirm) {
    final go = await confirmDialog(
      context,
      title: context.tr('cfm_logout'),
      icon: Icons.logout_rounded,
      confirm: context.tr('cfm_logout_btn'),
      cancel: context.tr('cancel'),
      body: Text(
        context.tr('cfm_logout_body'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, height: 1.45),
      ),
    );
    if (!go || !context.mounted) return;
  }
  await PushService.unregister(); // this phone stops getting alerts for this account
  await LiveHub.stop();
  await auth.signOut();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LoginPage()),
    (_) => false,
  );
}

class RoleHome extends StatelessWidget {
  final AppUser user;
  const RoleHome(this.user, {super.key});

  @override
  Widget build(BuildContext context) => switch (user.role) {
    Role.customer => CustomerHome(user),
    Role.landlord => LandlordHome(user),
    Role.admin => AdminHome(user),
  };
}

// ---------------- Shared shell + pieces ----------------
typedef TabDef = (IconData, String, Widget);

class _Shell extends StatefulWidget {
  final List<TabDef> tabs;

  /// Tab index -> a counter shown as a small badge on that tab.
  final Map<int, ValueListenable<int>> badges;

  /// Starts the realtime connection (notifications, chat) for this session.
  final bool live;
  const _Shell(this.tabs, {this.badges = const {}, this.live = true});
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _i = 0;
  final Set<int> _seen = {0}; // tabs are built the first time they are opened

  void _onTab() {
    final i = shellTab.value;
    if (i != _i && i >= 0 && i < widget.tabs.length) {
      setState(() {
        _i = i;
        _seen.add(i);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    shellTab.value = 0;
    shellTab.addListener(_onTab);
    if (widget.live) {
      registerChatOpener();
      registerNotificationOpeners();
      LiveHub.start();
    }
  }

  @override
  void dispose() {
    shellTab.removeListener(_onTab);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(
      index: _i,
      children: [
        for (var k = 0; k < widget.tabs.length; k++)
          _seen.contains(k)
              ? AnimatedOpacity(
                opacity: k == _i ? 1 : 0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOut,
                child: widget.tabs[k].$3,
              )
              : const SizedBox.shrink(),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _i,
      onDestinationSelected: (i) {
        shellTab.value = i;
        if (i != _i) {
          setState(() {
            _i = i;
            _seen.add(i);
          });
        }
      },
      destinations: [
        for (var k = 0; k < widget.tabs.length; k++)
          NavigationDestination(
            icon: _tabIcon(widget.tabs[k].$1, widget.badges[k]),
            label: widget.tabs[k].$2,
            tooltip: widget.tabs[k].$2,
          ),
      ],
    ),
  );
}

Widget _tabIcon(IconData icon, ValueListenable<int>? badge) {
  if (badge == null) return Icon(icon);
  return ValueListenableBuilder<int>(
    valueListenable: badge,
    builder: (_, n, __) => Badge(
      isLabelVisible: n > 0,
      label: Text(n > 99 ? '99+' : '$n'),
      child: Icon(icon),
    ),
  );
}

BoxDecoration _cardDeco(BuildContext c) => BoxDecoration(
  color: c.card,
  borderRadius: BorderRadius.circular(kRadius),
  boxShadow: c.isDark ? null : kShadow,
  border: c.isDark ? Border.all(color: c.line) : null,
);

class _Hero extends StatelessWidget {
  final AppUser user;
  final String title;
  final Widget? searchBox; // real, typeable search box (customer home only)
  const _Hero({required this.user, required this.title, this.searchBox});

  @override
  Widget build(BuildContext context) {
    final search = searchBox != null;
    final h = search ? 256.0 : 210.0;
    return SizedBox(
      height: search ? h + 30 : h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: h,
            child: Container(
              clipBehavior: Clip.hardEdge,
              decoration: const BoxDecoration(gradient: kGradient),
              child: Stack(
                children: [
                  Positioned(
                    right: -24,
                    bottom: -14,
                    child: Icon(
                      Icons.apartment_rounded,
                      size: 190,
                      color: Colors.white.withAlpha(28),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.home_work_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                context.tr('brand'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                              const Spacer(),
                              ValueListenableBuilder<int>(
                                valueListenable: LiveHub.unreadChats,
                                builder: (_, n, __) => Badge(
                                  isLabelVisible: n > 0,
                                  label: Text(n > 99 ? '99+' : '$n'),
                                  offset: const Offset(-2, 2),
                                  child: IconButton.filled(
                                    tooltip: 'Messages',
                                    style: IconButton.styleFrom(
                                      backgroundColor: Colors.white24,
                                      foregroundColor: Colors.white,
                                    ),
                                    icon: const Icon(
                                      Icons.chat_bubble_rounded,
                                      size: 20,
                                    ),
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const ConversationsPage(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 26,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: search ? 52 : 26),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (searchBox != null)
            Positioned(left: 20, right: 20, bottom: 0, child: searchBox!),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const _Section(this.text, {this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      22,
      trailing == null ? 20 : 8,
      trailing == null ? 12 : 4,
    ),
    child: Row(
      children: [
        Expanded(child: Text(text, style: kSub)),
        if (trailing != null) trailing!,
      ],
    ),
  );
}

// ---------------- Customer dashboard (the home page mockup) ----------------
class CustomerHome extends StatelessWidget {
  final AppUser user;
  const CustomerHome(this.user, {super.key});

  @override
  Widget build(BuildContext context) => _Shell([
    (Icons.home_rounded, context.tr('nav_home'), _CustomerFeed(user)),
    (Icons.search_rounded, context.tr('nav_search'), const SearchPage()),
    (
      Icons.notifications_none_rounded,
      context.tr('nav_alerts'),
      const NotificationsPage(),
    ),
    (
      Icons.person_outline_rounded,
      context.tr('nav_profile'),
      ProfilePage(user),
    ),
  ], badges: {2: LiveHub.unreadNotifications});
}

class _CustomerFeed extends StatefulWidget {
  final AppUser user;
  const _CustomerFeed(this.user);
  @override
  State<_CustomerFeed> createState() => _CustomerFeedState();
}

class _CustomerFeedState extends State<_CustomerFeed> {
  static const _palettes = [
    (Color(0xFF2B4FCB), Color(0xFF0B1B52)),
    (Color(0xFF0E7C86), Color(0xFF053A40)),
    (Color(0xFFB4533C), Color(0xFF5C2214)),
    (Color(0xFF6B3FA0), Color(0xFF2E1650)),
  ];

  List<Property> _props = [];
  Set<String> _favs = {};
  bool _loading = true;
  String? _error;
  String? _city; // category filter
  final _ctrl = TextEditingController();
  SearchFilters _filters = SearchFilters();

  @override
  void initState() {
    super.initState();
    favVersion.addListener(_onFavChanged);
    _load();
  }

  @override
  void dispose() {
    favVersion.removeListener(_onFavChanged);
    _ctrl.dispose();
    super.dispose();
  }

  void _onFavChanged() => _refreshFavs();

  Future<void> _refreshFavs() async {
    try {
      final ids = await ProfileService.favoriteIds();
      if (mounted) setState(() => _favs = ids);
    } on AuthException {
      // Keep what we have.
    }
  }

  Future<void> _load() async {
    try {
      final props = await ProfileService.listProperties();
      final favs = await ProfileService.favoriteIds();
      if (!mounted) return;
      setState(() {
        _props = props;
        _favs = favs;
        _loading = false;
        _error = null;
      });
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _toggle(Property p) async {
    final on = !_favs.contains(p.id);
    setState(() => on ? _favs.add(p.id) : _favs.remove(p.id));
    try {
      await ProfileService.setFavorite(p.id, on);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => on ? _favs.remove(p.id) : _favs.add(p.id));
        toast(context, e.message);
      }
    }
  }

  Widget _cityCard(String city, int count, int index) {
    final pal = _palettes[index % _palettes.length];
    final selected = _city == city;
    return Tappable(
      onTap: () => setState(() => _city = selected ? null : city),
      tooltip: city,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: 124,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? kAccent : Colors.transparent,
            width: 2.5,
          ),
          gradient: LinearGradient(
            colors: [pal.$1, pal.$2],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.filter_list_rounded,
                  key: ValueKey(selected),
                  size: 16,
                  color: selected ? kAccent : Colors.white54,
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    city,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    context.trn('properties_n', {'n': '$count'}),
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10.5,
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

  Widget _propertyCard(Property p) {
    final fav = _favs.contains(p.id);
    return Tappable(
      onTap: () => showPropertyDetails(context, p),
      child: Container(
        decoration: _cardDeco(context),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PropertyThumb(p.imageUrl),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: FavButton(on: fav, onTap: () => _toggle(p)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  Text(
                    p.city,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: kMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${money(p.price)} ${context.tr('per_month')}',
                    style: TextStyle(
                      color: context.accent,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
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

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final p in _props) {
      counts[p.city] = (counts[p.city] ?? 0) + 1;
    }
    final cities = counts.keys.toList()..sort();
    final shown =
        _props.where((p) => _city == null || p.city == _city).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _Hero(
            user: widget.user,
            title: context.tr('hero_title'),
            searchBox: NestSearchBox(
              controller: _ctrl,
              filters: _filters,
              all: _props,
              loading: _loading,
              ready: !_loading && _error == null,
              onFilters: (f) => setState(() => _filters = f),
              onSearch: () => runSearch(context, _props, _ctrl.text, _filters),
            ),
          ),
          if (_loading)
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: Shimmer(
                    child: Row(
                      children: [
                        Bone(width: 112, height: 96, radius: 16),
                        SizedBox(width: 12),
                        Bone(width: 112, height: 96, radius: 16),
                        SizedBox(width: 12),
                        Bone(width: 112, height: 96, radius: 16),
                      ],
                    ),
                  ),
                ),
                SkeletonCards(count: 4, shrink: true),
              ],
            )
          else if (_error != null)
            ErrorState(_error!, () {
              setState(() {
                _loading = true;
                _error = null;
              });
              _load();
            })
          else if (_props.isEmpty)
            EmptyState(Icons.apartment_rounded, context.tr('no_listings'))
          else ...[
            _Section(context.tr('categories')),
            SizedBox(
              height: 112,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: cities.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder:
                    (_, i) => _cityCard(cities[i], counts[cities[i]]!, i),
              ),
            ),
            _Section(
              _city == null
                  ? context.tr('recently_added')
                  : '${context.tr('recently_added')} · $_city',
              trailing:
                  _city == null
                      ? null
                      : TextButton(
                        onPressed: () => setState(() => _city = null),
                        child: Text(context.tr('show_all')),
                      ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOut,
              child: Padding(
                key: ValueKey(_city),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.86,
                  padding: EdgeInsets.zero,
                  children: [for (final p in shown.take(8)) _propertyCard(p)],
                ),
              ),
            ),
            if (shown.length > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: OutlinedButton(
                  onPressed:
                      () => runSearch(
                        context,
                        _props,
                        _city ?? '',
                        SearchFilters(),
                      ),
                  child: Text(
                    context.trn('view_all_n', {'n': '${shown.length}'}),
                  ),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

// ---------------- Landlord dashboard ----------------
class LandlordHome extends StatelessWidget {
  final AppUser user;
  const LandlordHome(this.user, {super.key});

  @override
  Widget build(BuildContext context) => _Shell([
    (Icons.dashboard_rounded, context.tr('nav_dashboard'), _LandlordFeed(user)),
    (
      Icons.apartment_rounded,
      context.tr('nav_listings'),
      const LandlordListingsPage(),
    ),
    (
      Icons.event_available_rounded,
      context.tr('nav_requests'),
      const LandlordRequestsPage(),
    ),
    (
      Icons.notifications_none_rounded,
      context.tr('nav_alerts'),
      const NotificationsPage(),
    ),
    (
      Icons.person_outline_rounded,
      context.tr('nav_profile'),
      ProfilePage(user),
    ),
  ], badges: {3: LiveHub.unreadNotifications});
}

/// Real numbers for the landlord dashboard cards.
class _LandlordNumbers {
  final int listings, bookings;
  const _LandlordNumbers(this.listings, this.bookings);
}

class _LandlordFeed extends StatefulWidget {
  final AppUser user;
  const _LandlordFeed(this.user);
  @override
  State<_LandlordFeed> createState() => _LandlordFeedState();
}

class _LandlordFeedState extends State<_LandlordFeed> {
  AppUser get user => widget.user;
  _LandlordNumbers? _n;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    shellTab.addListener(_onTab);
    LiveHub.dataTick.addListener(_load); // a booking / enquiry / listing changed
    _load();
  }

  @override
  void dispose() {
    shellTab.removeListener(_onTab);
    LiveHub.dataTick.removeListener(_load);
    super.dispose();
  }

  void _onTab() {
    if (shellTab.value == 0) _load(); // coming back to the dashboard
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        LandlordListingService.myListings(),
        ProfileService.loadSales(),
      ]);
      final bookings = (r[1] as List<Booking>).where((b) => b.status == 'paid');
      if (mounted) {
        setState(() {
          _n = _LandlordNumbers((r[0] as List).length, bookings.length);
          _failed = false;
        });
      }
    } on AuthException {
      if (mounted) setState(() => _failed = true);
    }
  }

  String _v(int? n) => n == null ? (_failed ? '–' : '…') : '$n';

  Widget _stat(BuildContext c, String n, String label, IconData icon) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(c),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: c.accent, size: 22),
              const SizedBox(height: 10),
              Text(n, style: kHead),
              Text(
                label,
                style: const TextStyle(color: kMuted, fontSize: 11.5),
              ),
            ],
          ),
        ),
      );

  Widget _action(
    BuildContext c,
    IconData icon,
    String text, {
    VoidCallback? onTap,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: _cardDeco(c),
    child: ListTile(
      leading: Icon(icon, color: c.accent),
      title: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap ?? () => toast(c, c.tr('coming_soon')),
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.zero,
    children: [
      _Hero(
        user: user,
        title: context.trn('landlord_hero', {'name': user.username}),
      ),
      _Section(context.tr('overview')),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            _stat(
              context,
              _v(_n?.listings),
              context.tr('listings'),
              Icons.apartment_rounded,
            ),
            const SizedBox(width: 12),
            _stat(
              context,
              _v(_n?.bookings),
              context.tr('requests'),
              Icons.event_available_rounded,
            ),
          ],
        ),
      ),
      _Section(context.tr('quick_actions')),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            _action(
              context,
              Icons.add_home_work_rounded,
              context.tr('add_listing'),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CreateListingPage()),
                );
                _load(); // show the new listing in the count straight away
              },
            ),
            _action(
              context,
              Icons.event_available_rounded,
              context.tr('handle_requests'),
              onTap: () => shellTab.value = 2,
            ),
          ],
        ),
      ),
    ],
  );
}

// ---------------- Admin console ----------------
class AdminHome extends StatelessWidget {
  final AppUser user;
  const AdminHome(this.user, {super.key});

  @override
  Widget build(BuildContext context) => _Shell([
    (
      Icons.dashboard_rounded,
      context.tr('nav_dashboard'),
      AdminDashboardTab(user, onGo: (i) => shellTab.value = i),
    ),
    (
      Icons.how_to_reg_rounded,
      context.tr('nav_applications'),
      const AdminRequestsTab(),
    ),
    (Icons.apartment_rounded, context.tr('nav_listings'), const AdminListingsTab()),
    (Icons.group_rounded, context.tr('nav_users'), const AdminUsersTab()),
    (
      Icons.person_outline_rounded,
      context.tr('nav_profile'),
      ProfilePage(user),
    ),
  ], live: false); // admins have no chat or alerts
}
