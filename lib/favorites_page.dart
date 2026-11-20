import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'auth_service.dart' show AuthException;
import 'home_pages.dart' show toast;
import 'profile_service.dart';
import 'search_page.dart' show showPropertyDetails;
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

enum FavSort { recent, low, high, name }

class FavFilters {
  String? city;
  Set<String> types = {};
  RangeValues? price; // null = no price filter
  int minBeds = 0;
  bool availableOnly = false;
  FavSort sort = FavSort.recent;

  FavFilters();

  FavFilters copy() => FavFilters()
    ..city = city
    ..types = {...types}
    ..price = price
    ..minBeds = minBeds
    ..availableOnly = availableOnly
    ..sort = sort;

  int get activeCount =>
      (city != null ? 1 : 0) +
      (types.isNotEmpty ? 1 : 0) +
      (price != null ? 1 : 0) +
      (minBeds > 0 ? 1 : 0) +
      (availableOnly ? 1 : 0) +
      (sort != FavSort.recent ? 1 : 0);
}

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  List<FavItem> _all = [];
  bool _loading = true;
  String? _error;
  final _q = TextEditingController();
  FavFilters _f = FavFilters();

  @override
  void initState() {
    super.initState();
    favVersion.addListener(_onFavChanged);
    _load();
  }

  @override
  void dispose() {
    favVersion.removeListener(_onFavChanged);
    _q.dispose();
    super.dispose();
  }

  void _onFavChanged() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await ProfileService.loadFavorites();
      if (!mounted) return;
      setState(() {
        _all = items;
        _loading = false;
        _error = null;
      });
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (!silent) _error = e.message;
        });
      }
    }
  }

  List<FavItem> get _shown {
    final q = _q.text.trim().toLowerCase();
    final list = _all.where((i) {
      final p = i.property;
      if (q.isNotEmpty) {
        final hay = '${p.title} ${p.city} ${p.address ?? ''} ${p.type}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      if (_f.city != null && p.city != _f.city) return false;
      if (_f.types.isNotEmpty && !_f.types.contains(p.type)) return false;
      final pr = _f.price;
      if (pr != null && (p.price < pr.start || p.price > pr.end)) return false;
      if (p.bedrooms < _f.minBeds) return false;
      if (_f.availableOnly && !p.available) return false;
      return true;
    }).toList();

    if (_f.sort == FavSort.low) {
      list.sort((a, b) => a.property.price.compareTo(b.property.price));
    } else if (_f.sort == FavSort.high) {
      list.sort((a, b) => b.property.price.compareTo(a.property.price));
    } else if (_f.sort == FavSort.name) {
      list.sort(
        (a, b) => a.property.title.toLowerCase().compareTo(b.property.title.toLowerCase()),
      );
    }
    return list;
  }

  Future<void> _remove(FavItem item) async {
    setState(() => _all.remove(item));
    try {
      await ProfileService.setFavorite(item.property.id, false);
      if (mounted) toast(context, context.tr('removed_fav'));
    } on AuthException catch (e) {
      if (mounted) {
        toast(context, e.message);
        _load(silent: true);
      }
    }
  }

  Future<void> _openFilters() async {
    final cities = _all.map((i) => i.property.city).toSet().toList()..sort();
    final types = _all.map((i) => i.property.type).toSet().toList()..sort();
    var lo = 0.0, hi = 1000.0;
    if (_all.isNotEmpty) {
      final prices = _all.map((i) => i.property.price);
      lo = (prices.reduce(math.min) / 100).floor() * 100.0;
      hi = (prices.reduce(math.max) / 100).ceil() * 100.0;
      if (hi <= lo) hi = lo + 100;
    }
    final result = await showModalBottomSheet<FavFilters>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FavFilterSheet(
        initial: _f,
        cities: cities,
        types: types,
        lo: lo,
        hi: hi,
      ),
    );
    if (result != null && mounted) setState(() => _f = result);
  }

  Widget _card(FavItem it) {
    final p = it.property;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Tappable(
        onTap: () => showPropertyDetails(context, p),
        child: Material(
        color: context.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: context.line),
        ),
        child: SizedBox(
          height: 104,
          child: Row(
            children: [
              SizedBox(width: 104, height: 104, child: PropertyThumb(p.imageUrl)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${p.city} · ${p.type}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                      Text(
                        '${context.trn('beds_n', {'n': '${p.bedrooms}'})} · ${context.trn('baths_n', {'n': '${p.bathrooms}'})}',
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            '${money(p.price)} ${context.tr('per_month')}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: context.accent,
                            ),
                          ),
                          if (!p.available) ...[
                            const SizedBox(width: 8),
                            Text(
                              context.tr('unavailable'),
                              style: const TextStyle(fontSize: 11, color: Colors.red),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: context.tr('remove_fav'),
                icon: const Icon(Icons.favorite_rounded, color: Colors.red),
                onPressed: () => _remove(it),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('fav_title'))),
      body: PageBody(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? ErrorState(_error!, _load)
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: SearchField(
                            controller: _q,
                            hint: context.tr('fav_search'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Badge(
                          isLabelVisible: _f.activeCount > 0,
                          label: Text('${_f.activeCount}'),
                          child: IconButton(
                            tooltip: context.tr('adv_search'),
                            icon: const Icon(Icons.tune_rounded),
                            onPressed: _openFilters,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _all.isEmpty
                        ? EmptyState(Icons.favorite_border_rounded, context.tr('fav_empty'))
                        : shown.isEmpty
                        ? EmptyState(Icons.search_off_rounded, context.tr('nothing_match'))
                        : RefreshIndicator(
                            onRefresh: () => _load(silent: true),
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                              children: [for (final it in shown) _card(it)],
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ---------------- Advanced search sheet ----------------
class _FavFilterSheet extends StatefulWidget {
  final FavFilters initial;
  final List<String> cities, types;
  final double lo, hi;
  const _FavFilterSheet({
    required this.initial,
    required this.cities,
    required this.types,
    required this.lo,
    required this.hi,
  });
  @override
  State<_FavFilterSheet> createState() => _FavFilterSheetState();
}

class _FavFilterSheetState extends State<_FavFilterSheet> {
  late FavFilters f = widget.initial.copy();
  late RangeValues range = f.price ?? RangeValues(widget.lo, widget.hi);

  String _sortLabel(FavSort s) => switch (s) {
    FavSort.recent => context.tr('sort_recent'),
    FavSort.low => context.tr('sort_low'),
    FavSort.high => context.tr('sort_high'),
    FavSort.name => context.tr('sort_name'),
  };

  void _apply() {
    f.price = (range.start == widget.lo && range.end == widget.hi) ? null : range;
    Navigator.of(context).pop(f);
  }

  void _reset() => setState(() {
    f = FavFilters();
    range = RangeValues(widget.lo, widget.hi);
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('adv_search'), style: kSub),
          const SizedBox(height: 14),
          Text(context.tr('city'), style: const TextStyle(fontSize: 12, color: kMuted)),
          DropdownButtonFormField<String?>(
            // ignore: deprecated_member_use
            value: f.city,
            items: [
              DropdownMenuItem<String?>(value: null, child: Text(context.tr('all_cities'))),
              for (final c in widget.cities) DropdownMenuItem<String?>(value: c, child: Text(c)),
            ],
            onChanged: (v) => setState(() => f.city = v),
          ),
          const SizedBox(height: 16),
          Text(context.tr('prop_type'), style: const TextStyle(fontSize: 12, color: kMuted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final t in widget.types)
                FilterChip(
                  label: Text(t),
                  selected: f.types.contains(t),
                  onSelected: (on) => setState(() => on ? f.types.add(t) : f.types.remove(t)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${context.tr('price_range')}: ${money(range.start)} - ${money(range.end)}',
            style: const TextStyle(fontSize: 12, color: kMuted),
          ),
          RangeSlider(
            values: range,
            min: widget.lo,
            max: widget.hi,
            divisions: math.max(1, ((widget.hi - widget.lo) / 100).round()),
            labels: RangeLabels(money(range.start), money(range.end)),
            onChanged: (v) => setState(() => range = v),
          ),
          Text(context.tr('bedrooms_min'), style: const TextStyle(fontSize: 12, color: kMuted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final n in [0, 1, 2, 3])
                ChoiceChip(
                  label: Text(n == 0 ? context.tr('any') : (n == 3 ? '3+' : '$n')),
                  selected: f.minBeds == n,
                  onSelected: (_) => setState(() => f.minBeds = n),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('available_only'), style: const TextStyle(fontSize: 14)),
            value: f.availableOnly,
            onChanged: (v) => setState(() => f.availableOnly = v),
          ),
          Text(context.tr('sort_by'), style: const TextStyle(fontSize: 12, color: kMuted)),
          DropdownButtonFormField<FavSort>(
            // ignore: deprecated_member_use
            value: f.sort,
            items: [
              for (final s in FavSort.values)
                DropdownMenuItem(value: s, child: Text(_sortLabel(s))),
            ],
            onChanged: (v) => setState(() => f.sort = v ?? f.sort),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: _reset, child: Text(context.tr('reset'))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(onPressed: _apply, child: Text(context.tr('apply'))),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
