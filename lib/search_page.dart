// NestFinder search flow using REAL listings from Supabase:
//   SearchPage  -> the Search TAB: type, edit advanced filters, press Search; recent + explore areas
//   Filter sheet -> sort, price, type, bedroom, bathroom, "View N Properties"
//   ResultsPage -> chips, List <-> Maps toggle, favourites, details + real booking
// Map pins need latitude/longitude on the listing (see supabase_add_coordinates.sql).
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart' show AuthException;
import 'campuses.dart';
import 'profile_service.dart';
import 'property_detail_page.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

// Map centre / distance origin = the campus chosen in the student's profile
// (UTHM until they choose one). See campuses.dart.
LatLng get _campus => CampusState.current.point;
const _sorts = ['Recommended', 'Newest', 'Lowest Price', 'Highest Price'];

double? _km(Property p) =>
    (p.lat == null || p.lng == null)
        ? null
        : const Distance().as(
          LengthUnit.Kilometer,
          _campus,
          LatLng(p.lat!, p.lng!),
        );

void _snack(ScaffoldMessengerState m, String text) => m.showSnackBar(
  SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
);

// ------------------------------------------------------------------- filters
class SearchFilters {
  String sort;
  double? min, max;
  Set<String> types;
  int? beds, baths; // 5 = 5+ beds, 4 = 4+ baths
  double? maxKm; // only listings within this distance of campus
  SearchFilters({
    this.sort = 'Recommended',
    this.min,
    this.max,
    Set<String>? types,
    this.beds,
    this.baths,
    this.maxKm,
  }) : types = types ?? {};

  SearchFilters copy() => SearchFilters(
    sort: sort,
    min: min,
    max: max,
    types: {...types},
    beds: beds,
    baths: baths,
    maxKm: maxKm,
  );

  int get count =>
      (sort != 'Recommended' ? 1 : 0) +
      (min != null || max != null ? 1 : 0) +
      (types.isNotEmpty ? 1 : 0) +
      (beds != null ? 1 : 0) +
      (baths != null ? 1 : 0) +
      (maxKm != null ? 1 : 0);

  bool get active => count > 0;

  /// Short human-readable list of what is switched on (shown under the search box).
  List<String> get labels => [
    if (sort != 'Recommended') sort,
    if (min != null || max != null)
      'RM ${min?.round() ?? 0} - ${max == null ? 'any' : max!.round()}',
    ...types,
    if (beds != null) '${beds == 5 ? '5+' : beds} Bed',
    if (baths != null) '${baths == 4 ? '4+' : baths} Bath',
    if (maxKm != null) 'Within ${maxKm!.toStringAsFixed(0)} km',
  ];
}

List<Property> _apply(List<Property> all, String query, SearchFilters f) {
  final q = query.trim().toLowerCase();
  final list =
      all.where((p) {
        if (q.isNotEmpty &&
            !'${p.title} ${p.city} ${p.address ?? ''} ${p.type}'
                .toLowerCase()
                .contains(q)) {
          return false;
        }
        if (f.min != null && p.price < f.min!) return false;
        if (f.max != null && p.price > f.max!) return false;
        if (f.types.isNotEmpty && !f.types.contains(p.type)) return false;
        if (f.beds != null &&
            (f.beds == 5 ? p.bedrooms < 5 : p.bedrooms != f.beds)) {
          return false;
        }
        if (f.baths != null &&
            (f.baths == 4 ? p.bathrooms < 4 : p.bathrooms != f.baths)) {
          return false;
        }
        if (f.maxKm != null) {
          final km = _km(p); // a listing without a map pin cannot be placed
          if (km == null || km > f.maxKm!) return false;
        }
        return true;
      }).toList();
  switch (f.sort) {
    case 'Newest':
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    case 'Lowest Price':
      list.sort((a, b) => a.price.compareTo(b.price));
    case 'Highest Price':
      list.sort((a, b) => b.price.compareTo(a.price));
    default: // Recommended: closest to campus first, listings without a pin last
      list.sort((a, b) {
        final ka = _km(a), kb = _km(b);
        if (ka != null && kb != null) return ka.compareTo(kb);
        if (ka != null) return -1;
        if (kb != null) return 1;
        return b.createdAt.compareTo(a.createdAt);
      });
  }
  return list;
}

// -------------------------------------------------------------- small pieces
class _Pill extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  const _Pill(this.text, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) => Tappable(
    onTap: onTap,
    radius: 6,
    hoverScale: 1.05,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? context.accent : context.card,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: selected ? context.accent : context.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            child:
                selected
                    ? const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    )
                    : const SizedBox.shrink(),
          ),
          Text(
            text,
            style: TextStyle(
              fontSize: 12.5,
              color: selected ? Colors.white : null,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}

class _DropChip<T> extends StatefulWidget {
  final String label;
  final bool active;
  final List<(T, String)> items;
  final ValueChanged<T> onPick;
  const _DropChip({
    required this.label,
    required this.active,
    required this.items,
    required this.onPick,
  });

  @override
  State<_DropChip<T>> createState() => _DropChipState<T>();
}

class _DropChipState<T> extends State<_DropChip<T>> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final hot = widget.active || _hover;
    return PopupMenuButton<T>(
      tooltip: widget.label,
      onSelected: widget.onPick,
      itemBuilder:
          (_) => [
            for (final i in widget.items)
              PopupMenuItem<T>(value: i.$1, child: Text(i.$2)),
          ],
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _hover ? context.accent.withAlpha(22) : null,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: hot ? context.accent : context.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: widget.active ? context.accent : null,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: hot ? context.accent : kMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _meta(IconData i, String t) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(i, size: 13, color: kMuted),
    const SizedBox(width: 3),
    Text(t, style: const TextStyle(fontSize: 10.5, color: kMuted)),
    const SizedBox(width: 8),
  ],
);

Widget _metaRow(Property p) {
  final km = _km(p);
  return Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    runSpacing: 4,
    children: [
      _meta(Icons.bed_rounded, '${p.bedrooms} Bed'),
      _meta(Icons.bathtub_outlined, '${p.bathrooms} Bath'),
      if (km != null)
        _meta(Icons.place_outlined, '${km.toStringAsFixed(1)} km'),
      const VerifiedBadge(),
    ],
  );
}

// --------------------------------------------------------------- filter sheet
Future<SearchFilters?> _openFilter(
  BuildContext context,
  List<Property> all,
  SearchFilters current,
  String query,
) async {
  final f = current.copy();
  final minC = TextEditingController(text: f.min?.round().toString() ?? '');
  final maxC = TextEditingController(text: f.max?.round().toString() ?? '');
  final types = all.map((p) => p.type).toSet().toList()..sort();

  Widget label(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      t,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
    ),
  );

  final res = await showModalBottomSheet<SearchFilters>(
    context: context,
    isScrollControlled: true,
    builder:
        (ctx) => StatefulBuilder(
          builder: (ctx, setSheet) {
            final count = _apply(all, query, f).length;
            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.9,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Center(
                            child: Text(
                              'Filter',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          label('Sort by'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final s in _sorts)
                                _Pill(
                                  s,
                                  f.sort == s,
                                  () => setSheet(() => f.sort = s),
                                ),
                            ],
                          ),
                          label('Price (RM / month)'),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: minC,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    hintText: 'Minimum',
                                    prefixText: 'RM ',
                                  ),
                                  onChanged:
                                      (v) => setSheet(
                                        () => f.min = double.tryParse(v),
                                      ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: maxC,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    hintText: 'Maximum',
                                    prefixText: 'RM ',
                                  ),
                                  onChanged:
                                      (v) => setSheet(
                                        () => f.max = double.tryParse(v),
                                      ),
                                ),
                              ),
                            ],
                          ),
                          if (types.isNotEmpty) label('Property Type'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final t in types)
                                _Pill(
                                  t,
                                  f.types.contains(t),
                                  () => setSheet(() {
                                    f.types.contains(t)
                                        ? f.types.remove(t)
                                        : f.types.add(t);
                                  }),
                                ),
                            ],
                          ),
                          label('Bedroom'),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final n in [1, 2, 3, 4, 5])
                                _Pill(
                                  n == 5 ? '5+' : '$n',
                                  f.beds == n,
                                  () => setSheet(
                                    () => f.beds = f.beds == n ? null : n,
                                  ),
                                ),
                            ],
                          ),
                          label('Bathroom'),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final n in [1, 2, 3, 4])
                                _Pill(
                                  n == 4 ? '4+' : '$n',
                                  f.baths == n,
                                  () => setSheet(
                                    () => f.baths = f.baths == n ? null : n,
                                  ),
                                ),
                            ],
                          ),
                          label('Distance from campus (${CampusState.current.short})'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final km in [1.0, 2.0, 3.0, 5.0, 10.0])
                                _Pill(
                                  'Within ${km.toStringAsFixed(0)} km',
                                  f.maxKm == km,
                                  () => setSheet(
                                    () => f.maxKm = f.maxKm == km ? null : km,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed:
                                  () => setSheet(() {
                                    f.sort = 'Recommended';
                                    f.min = f.max = f.beds = f.baths = f.maxKm = null;
                                    f.types.clear();
                                    minC.clear();
                                    maxC.clear();
                                  }),
                              child: const Text('Reset Filter'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              onPressed: () => Navigator.pop(ctx, f),
                              child: Text(ctx.trn('apply_n', {'n': '$count'})),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
  );
  minC.dispose();
  maxC.dispose();
  return res;
}

// ------------------------------------------------------- search helpers
// Recent searches are kept per account, so one login never shows another
// login's history on the same device. Signed-out searches use their own key.
String get _recentKey =>
    'recent_searches_${sb.Supabase.instance.client.auth.currentUser?.id ?? 'guest'}';

Future<List<String>> recentSearches() async {
  try {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_recentKey) ?? [];
  } catch (_) {
    return [];
  }
}

Future<void> saveRecentSearches(List<String> list) async {
  try {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_recentKey, list);
  } catch (_) {}
}

Future<void> _rememberSearch(String q) async {
  final cur = await recentSearches();
  await saveRecentSearches(
    [
      q,
      ...cur.where((r) => r.toLowerCase() != q.toLowerCase()),
    ].take(8).toList(),
  );
}

/// Saves the words (if any) and opens the results screen with a soft slide.
bool _searching =
    false; // blocks double-clicks that would stack two result pages

Future<void> runSearch(
  BuildContext context,
  List<Property> all,
  String query,
  SearchFilters filters,
) async {
  if (_searching) return;
  _searching = true;
  try {
    final q = query.trim();
    if (q.isNotEmpty) await _rememberSearch(q);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ResultsPage(all, q, filters)),
    );
  } finally {
    _searching = false;
  }
}

/// The live search box used on the Home screen and on the Search tab.
/// Type -> (optional) open advanced filters and edit -> press Search.
class NestSearchBox extends StatelessWidget {
  final TextEditingController controller;
  final SearchFilters filters;
  final List<Property> all;
  final bool loading, ready;
  final ValueChanged<SearchFilters> onFilters;
  final VoidCallback onSearch;
  const NestSearchBox({
    super.key,
    required this.controller,
    required this.filters,
    required this.all,
    required this.loading,
    required this.ready,
    required this.onFilters,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) => LiveSearchBox(
    controller: controller,
    hint: context.tr('search_here'),
    searchLabel: context.tr('search'),
    filterTooltip: context.tr('adv_search'),
    clearTooltip: context.tr('clear'),
    filterCount: filters.count,
    loading: loading,
    onSearch: ready ? onSearch : null,
    onFilter: () async {
      if (!ready) {
        _snack(ScaffoldMessenger.of(context), context.tr('wait_listings'));
        return;
      }
      final r = await _openFilter(context, all, filters, controller.text);
      if (r != null) onFilters(r);
    },
  );
}

// ------------------------------------------------------- details (full page)
/// Opens the full property page (Description / Property Detail tabs with
/// Request Info and Rent Now). See property_detail_page.dart and rental_flow.dart.
void showPropertyDetails(BuildContext context, Property p) =>
    openPropertyDetail(context, p);

// ------------------------------------------------------------------ Search tab
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  static const _tileColors = [
    Color(0xFF2B4FCB),
    Color(0xFF0E7C86),
    Color(0xFFB4533C),
    Color(0xFF6B3FA0),
  ];

  final _ctrl = TextEditingController();
  List<String> _recent = [];
  List<Property> _all = [];
  SearchFilters _filters = SearchFilters();
  bool _loading = true;
  String? _error;

  bool get _ready => !_loading && _error == null;

  @override
  void initState() {
    super.initState();
    CampusState.notifier.addListener(_onCampus);
    CampusState.refresh();
    _loadRecent();
    _load();
  }

  void _onCampus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    CampusState.notifier.removeListener(_onCampus);
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final r = await recentSearches();
    if (mounted) setState(() => _recent = r);
  }

  Future<void> _load() async {
    try {
      final props = await ProfileService.listProperties();
      if (!mounted) return;
      setState(() {
        _all = props;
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

  Future<void> _go(String q) async {
    if (!_ready) {
      _snack(ScaffoldMessenger.of(context), context.tr('wait_listings'));
      return;
    }
    _ctrl.value = TextEditingValue(
      text: q.trim(),
      selection: TextSelection.collapsed(offset: q.trim().length),
    );
    await runSearch(context, _all, q, _filters);
    if (mounted) _loadRecent();
  }

  Widget _filterSummary() => AnimatedSize(
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
    alignment: Alignment.topCenter,
    child:
        _filters.active
            ? Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final l in _filters.labels)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: context.accent.withAlpha(26),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              l,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: context.accent,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _filters = SearchFilters()),
                    child: Text(context.tr('clear_filters')),
                  ),
                ],
              ),
            )
            : const SizedBox(width: double.infinity),
  );

  List<Widget> _content() {
    if (_loading) {
      return const [
        SkeletonWideCards(count: 2, shrink: true, padding: EdgeInsets.zero),
      ];
    }
    if (_error != null) {
      return [
        ErrorState(_error!, () {
          setState(() {
            _loading = true;
            _error = null;
          });
          _load();
        }),
      ];
    }
    final counts = <String, int>{};
    for (final p in _all) {
      counts[p.city] = (counts[p.city] ?? 0) + 1;
    }
    final cities = counts.keys.toList()..sort();

    return [
      if (_recent.isNotEmpty) ...[
        Text(context.tr('recent_searches'), style: kSub),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in _recent)
              Tappable(
                onTap: () => _go(r),
                radius: 6,
                hoverScale: 1.05,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
                  decoration: BoxDecoration(
                    color: context.card,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: context.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.history_rounded,
                        size: 14,
                        color: kMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(r, style: const TextStyle(fontSize: 12.5)),
                      const SizedBox(width: 4),
                      Tappable(
                        radius: 10,
                        hoverScale: 1.25,
                        tooltip: context.tr('clear'),
                        onTap: () {
                          setState(() => _recent.remove(r));
                          saveRecentSearches(_recent);
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(2),
                          child: Icon(
                            Icons.close_rounded,
                            size: 15,
                            color: kMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 26),
      ],
      Text(context.tr('explore_areas'), style: kSub),
      const SizedBox(height: 12),
      if (cities.isEmpty)
        Text(context.tr('no_listings'), style: const TextStyle(color: kMuted))
      else
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.1,
          children: [
            for (var i = 0; i < cities.length; i++)
              Tappable(
                onTap: () => _go(cities[i]),
                radius: 8,
                hoverScale: 1.04,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: LinearGradient(
                      colors: [
                        _tileColors[i % _tileColors.length],
                        const Color(0xFF111827),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      const Positioned(
                        top: 0,
                        right: 0,
                        child: Icon(
                          Icons.arrow_outward_rounded,
                          size: 16,
                          color: Colors.white70,
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomLeft,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cities[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              context.trn('properties_n', {
                                'n': '${counts[cities[i]]}',
                              }),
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
              ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('nav_search'))),
    body: PageBody(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            NestSearchBox(
              controller: _ctrl,
              filters: _filters,
              all: _all,
              loading: _loading,
              ready: _ready,
              onFilters: (f) => setState(() => _filters = f),
              onSearch: () => _go(_ctrl.text),
            ),
            _filterSummary(),
            const SizedBox(height: 24),
            ..._content(),
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------------ Map pin
/// A map pin that shows its name (and price) in a bubble while hovered.
class _MapPin extends StatefulWidget {
  final IconData icon;
  final double size;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  const _MapPin({
    required this.icon,
    required this.size,
    required this.color,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  @override
  State<_MapPin> createState() => _MapPinState();
}

class _MapPinState extends State<_MapPin> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: widget.onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          AnimatedScale(
            scale: _hover ? 1.2 : 1,
            alignment: Alignment.bottomCenter,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            child: Icon(widget.icon, size: widget.size, color: widget.color),
          ),
          Positioned(
            left: -90,
            right: -90,
            bottom: 40,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _hover ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xE6111827),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                        if (widget.subtitle != null)
                          Text(
                            widget.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

// ------------------------------------------------------------------ Results page
class ResultsPage extends StatefulWidget {
  final List<Property> all;
  final String query;
  final SearchFilters filters;
  const ResultsPage(this.all, this.query, this.filters, {super.key});
  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  late final _ctrl = TextEditingController(text: widget.query);
  late SearchFilters _f = widget.filters.copy();
  Set<String> _favs = {};
  bool _map = false;
  String? _selected;

  @override
  void initState() {
    super.initState();
    favVersion.addListener(_refreshFavs);
    _ctrl.addListener(_onText);
    CampusState.notifier.addListener(_onText); // campus changed: redraw
    CampusState.refresh();
    _refreshFavs();
  }

  void _onText() {
    if (mounted) setState(() {});
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final q = _ctrl.text.trim();
    if (q.isNotEmpty) _rememberSearch(q);
  }

  @override
  void dispose() {
    favVersion.removeListener(_refreshFavs);
    CampusState.notifier.removeListener(_onText);
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _refreshFavs() async {
    try {
      final ids = await ProfileService.favoriteIds();
      if (mounted) setState(() => _favs = ids);
    } on AuthException {
      // keep what we have
    }
  }

  Future<void> _toggleFav(Property p) async {
    final messenger = ScaffoldMessenger.of(context);
    final on = !_favs.contains(p.id);
    setState(() => on ? _favs.add(p.id) : _favs.remove(p.id));
    try {
      await ProfileService.setFavorite(p.id, on);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => on ? _favs.remove(p.id) : _favs.add(p.id));
        _snack(messenger, e.message);
      }
    }
  }

  Future<void> _filter() async {
    final r = await _openFilter(context, widget.all, _f, _ctrl.text);
    if (r != null && mounted) setState(() => _f = r);
  }

  Widget _card(Property p) {
    final fav = _favs.contains(p.id);
    final where =
        (p.address == null || p.address!.isEmpty)
            ? p.city
            : '${p.address}, ${p.city}';
    return Tappable(
      onTap: () => showPropertyDetails(context, p),
      radius: 14,
      glow: true,
      child: Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PropertyThumb(p.imageUrl),
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 70,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.transparent, Color(0xB0000000)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    bottom: 8,
                    child: Text(
                      '${money(p.price)} ${context.tr('per_month')}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(235),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        p.type,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: FavButton(on: fav, onTap: () => _toggleFav(p)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.place_outlined, size: 13, color: kMuted),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          where,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5, color: kMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _metaRow(p),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _mapView(List<Property> res) {
    final pinned = res.where((p) => p.lat != null && p.lng != null).toList();
    Property? sel;
    for (final p in pinned) {
      if (p.id == _selected) sel = p;
    }
    final pts = [_campus, for (final p in pinned) LatLng(p.lat!, p.lng!)];
    final missing = res.length - pinned.length;

    return Stack(
      children: [
        FlutterMap(
          key: ValueKey(CampusState.current.name), // rebuild if campus changes
          options: MapOptions(
            initialCenter: _campus,
            initialZoom: 14,
            initialCameraFit:
                pts.length > 1
                    ? CameraFit.coordinates(
                      coordinates: pts,
                      padding: const EdgeInsets.all(60),
                      maxZoom: 16,
                    )
                    : null,
            onTap: (_, point) => setState(() => _selected = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.nestfinder',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: _campus,
                  width: 40,
                  height: 40,
                  child: _MapPin(
                    icon: Icons.school_rounded,
                    size: 30,
                    color: const Color(0xFF2B4FCB),
                    title: '${CampusState.current.name} campus',
                  ),
                ),
                for (final p in pinned)
                  Marker(
                    point: LatLng(p.lat!, p.lng!),
                    width: 40,
                    height: 40,
                    alignment: Alignment.topCenter,
                    child: _MapPin(
                      icon: Icons.location_on_rounded,
                      size: p.id == _selected ? 42 : 34,
                      color:
                          p.id == _selected ? kAccent : const Color(0xFF1F2937),
                      title: p.title,
                      subtitle:
                          '${p.city} · ${money(p.price)} ${context.tr('per_month')}',
                      onTap: () => setState(() => _selected = p.id),
                    ),
                  ),
              ],
            ),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
        if (sel != null)
          Positioned(
            top: 12,
            left: 40,
            right: 40,
            child: Tappable(
              onTap: () => showPropertyDetails(context, sel!),
              radius: 10,
              hoverScale: 1.01,
              child: Container(
                decoration: BoxDecoration(
                  color: context.card,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(blurRadius: 12, color: Colors.black26),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 90,
                      width: double.infinity,
                      child: PropertyThumb(sel.imageUrl),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sel.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            '${money(sel.price)} ${context.tr('per_month')}',
                            style: TextStyle(
                              color: context.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _metaRow(sel),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (missing > 0)
          Positioned(
            left: 12,
            bottom: 24,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: context.line),
              ),
              child: Text(
                '$missing listing${missing == 1 ? '' : 's'} without a map location',
                style: const TextStyle(fontSize: 11.5, color: kMuted),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final res = _apply(widget.all, _ctrl.text, _f);
    final types = widget.all.map((p) => p.type).toSet().toList()..sort();
    final q = _ctrl.text.trim();

    Widget body;
    if (res.isEmpty) {
      body = KeyedSubtree(
        key: const ValueKey('empty'),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.search_off_rounded, size: 56, color: context.line),
                const SizedBox(height: 12),
                Text(
                  context.tr('nothing_match'),
                  style: kSub,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('no_match_hint'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kMuted, fontSize: 12.5),
                ),
                if (_f.active) ...[
                  const SizedBox(height: 14),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: () => setState(() => _f = SearchFilters()),
                    child: Text(context.tr('clear_filters')),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    } else if (_map) {
      body = KeyedSubtree(key: const ValueKey('map'), child: _mapView(res));
    } else {
      body = GridView.builder(
        key: const ValueKey('list'),
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 300,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.8,
        ),
        itemCount: res.length,
        itemBuilder:
            (_, i) => FadeSlide(
              key: ValueKey(res[i].id),
              index: i < 6 ? i : 6,
              child: _card(res[i]),
            ),
      );
    }

    return Scaffold(
      bottomNavigationBar: const CustomerNavBar(selected: 1),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: context.tr('back'),
                        icon: const Icon(Icons.arrow_back_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: LiveSearchBox(
                          controller: _ctrl,
                          hint: context.tr('search_here'),
                          searchLabel: context.tr('search'),
                          filterTooltip: context.tr('adv_search'),
                          clearTooltip: context.tr('clear'),
                          filterCount: _f.count,
                          onFilter: _filter,
                          onSearch: _submit,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              q.isEmpty
                                  ? context.tr('all_props')
                                  : context.trn('results_for', {'q': q}),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: kSub,
                            ),
                            const SizedBox(height: 2),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: Text(
                                context.trn('n_found', {'n': '${res.length}'}),
                                key: ValueKey(res.length),
                                style: const TextStyle(
                                  color: kMuted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SegmentedButton<bool>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        segments: [
                          ButtonSegment(
                            value: false,
                            icon: const Icon(Icons.grid_view_rounded, size: 18),
                            label: Text(context.tr('view_list')),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: const Icon(Icons.map_outlined, size: 18),
                            label: Text(context.tr('view_map')),
                          ),
                        ],
                        selected: {_map},
                        onSelectionChanged:
                            (v) => setState(() {
                              _map = v.first;
                              _selected = null;
                            }),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    children: [
                      _DropChip<String>(
                        label: 'Sort',
                        active: _f.sort != 'Recommended',
                        items: [for (final s in _sorts) (s, s)],
                        onPick: (v) => setState(() => _f.sort = v),
                      ),
                      const SizedBox(width: 8),
                      _DropChip<int>(
                        label:
                            _f.beds == null
                                ? 'Bedrooms'
                                : '${_f.beds == 5 ? '5+' : _f.beds} Bed',
                        active: _f.beds != null,
                        items: const [
                          (0, 'Any'),
                          (1, '1'),
                          (2, '2'),
                          (3, '3'),
                          (4, '4'),
                          (5, '5+'),
                        ],
                        onPick:
                            (v) => setState(() => _f.beds = v == 0 ? null : v),
                      ),
                      const SizedBox(width: 8),
                      _DropChip<int>(
                        label:
                            _f.max == null ? 'Price' : '≤ RM${_f.max!.round()}',
                        active: _f.max != null || _f.min != null,
                        items: const [
                          (0, 'Any'),
                          (300, 'Up to RM300'),
                          (500, 'Up to RM500'),
                          (800, 'Up to RM800'),
                          (1200, 'Up to RM1200'),
                        ],
                        onPick:
                            (v) => setState(() {
                              _f.min = null;
                              _f.max = v == 0 ? null : v.toDouble();
                            }),
                      ),
                      const SizedBox(width: 8),
                      _DropChip<String>(
                        label:
                            _f.types.isEmpty
                                ? 'Property Type'
                                : _f.types.join(', '),
                        active: _f.types.isNotEmpty,
                        items: [('Any', 'Any'), for (final t in types) (t, t)],
                        onPick:
                            (v) => setState(() {
                              _f.types = v == 'Any' ? {} : {v};
                            }),
                      ),
                      if (_f.active) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () => setState(() => _f = SearchFilters()),
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: Text(context.tr('clear_filters')),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
