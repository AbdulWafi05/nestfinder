import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'lifestyle.dart';
import 'profile_service.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

/// Profile > Housemate preferences. The student answers the same questions a
/// landlord uses to describe the house; the answers drive the match score.
class HousematePrefsPage extends StatefulWidget {
  const HousematePrefsPage({super.key});
  @override
  State<HousematePrefsPage> createState() => _HousematePrefsPageState();
}

class _HousematePrefsPageState extends State<HousematePrefsPage> {
  final Map<String, int> _a = {};
  bool _loading = true, _busy = false;

  @override
  void initState() {
    super.initState();
    ProfileService.loadMyLifestyle().then((m) {
      if (!mounted) return;
      setState(() {
        _a.addAll(m);
        _loading = false;
      });
    });
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await ProfileService.saveMyLifestyle(_a);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            e.message.toLowerCase().contains('lifestyle')
                ? 'Housemate preferences are not set up on the server yet'
                : e.message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Housemate preferences')),
    body: PageBody(
      child: _loading
          ? const SkeletonList(thumb: false, count: 6)
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [
                const Text(
                  'Tell us how you like to live. On every listing you will see how well you match the house. Only you see your answers.',
                  style: TextStyle(color: kMuted, fontSize: 13, height: 1.45),
                ),
                for (final q in kLifestyleQs) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Icon(q.icon, size: 18, color: context.accent),
                      const SizedBox(width: 8),
                      Text(
                        q.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < q.me.length; i++)
                        ChoiceChip(
                          label: Text(q.me[i], style: const TextStyle(fontSize: 12.5)),
                          selected: _a[q.key] == i,
                          onSelected: (on) => setState(() {
                            if (on) {
                              _a[q.key] = i;
                            } else {
                              _a.remove(q.key);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 26),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save preferences'),
                ),
              ],
            ),
    ),
  );
}

/// "How well do I match this house?" card for the listing detail page.
/// Hidden for landlords / admins, and when the landlord described nothing.
class HousemateMatchCard extends StatefulWidget {
  final Property property;
  const HousemateMatchCard(this.property, {super.key});
  @override
  State<HousemateMatchCard> createState() => _HousemateMatchCardState();
}

class _HousemateMatchCardState extends State<HousemateMatchCard> {
  bool _loading = true, _customer = false;
  Map<String, int> _mine = {};
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final u = await auth.currentUser();
      _customer = u?.role == Role.customer;
      if (_customer) _mine = await ProfileService.loadMyLifestyle();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _setPrefs() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const HousematePrefsPage()),
    );
    if (saved == true) _load();
  }

  Color _c(double s) => s >= 1
      ? const Color(0xFF1E8E3E)
      : s > 0
      ? const Color(0xFFE08A00)
      : const Color(0xFFD93025);

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    if (_loading || !_customer || p.lifestyle.length < 3) {
      return const SizedBox.shrink();
    }
    final box = BoxDecoration(
      color: context.soft,
      borderRadius: BorderRadius.circular(12),
    );
    if (_mine.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(top: 18),
        padding: const EdgeInsets.all(14),
        decoration: box,
        child: Row(
          children: [
            Icon(Icons.diversity_3_outlined, color: context.accent),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'See how well you match this house',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
            ),
            TextButton(onPressed: _setPrefs, child: const Text('Set up')),
          ],
        ),
      );
    }
    final r = compareLifestyle(p.lifestyle, _mine);
    if (!r.enough) {
      return Container(
        margin: const EdgeInsets.only(top: 18),
        padding: const EdgeInsets.all(14),
        decoration: box,
        child: Row(
          children: [
            Icon(Icons.diversity_3_outlined, color: context.accent),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Answer a few more housemate preferences to see your match',
                style: TextStyle(fontSize: 13),
              ),
            ),
            TextButton(onPressed: _setPrefs, child: const Text('Edit')),
          ],
        ),
      );
    }
    final pct = r.percent;
    final col = pct >= 75
        ? const Color(0xFF1E8E3E)
        : pct >= 50
        ? const Color(0xFFE08A00)
        : const Color(0xFFD93025);
    return Container(
      margin: const EdgeInsets.only(top: 18),
      decoration: box,
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: pct / 100,
                          strokeWidth: 5,
                          color: col,
                          backgroundColor: col.withValues(alpha: 0.15),
                        ),
                        Text(
                          '$pct%',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: col,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Housemate match',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          pct >= 75
                              ? 'Great fit for how you live'
                              : pct >= 50
                              ? 'Some differences to check'
                              : 'Quite different from your preferences',
                          style: const TextStyle(fontSize: 12, color: kMuted),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: kMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                children: [
                  for (final m in r.rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Icon(
                            m.score >= 1
                                ? Icons.check_circle_rounded
                                : m.score > 0
                                ? Icons.remove_circle_rounded
                                : Icons.cancel_rounded,
                            size: 18,
                            color: _c(m.score),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${m.q.title}: ${m.q.house[m.houseIdx]}',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Text(
                            'You: ${m.q.me[m.myIdx]}',
                            style: const TextStyle(fontSize: 11.5, color: kMuted),
                          ),
                        ],
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _setPrefs,
                      child: const Text('Edit my preferences'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// House rules section of the listing: the landlord's chosen rules + free text.
class HouseRulesView extends StatelessWidget {
  final Property property;
  const HouseRulesView(this.property, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = property;
    final chips = <Widget>[
      for (final q in kLifestyleQs)
        if (p.lifestyle[q.key] != null)
          Chip(
            avatar: Icon(q.icon, size: 16, color: kMuted),
            label: Text(
              q.house[p.lifestyle[q.key]!],
              style: const TextStyle(fontSize: 12),
            ),
            visualDensity: VisualDensity.compact,
          ),
    ];
    if (chips.isEmpty && p.houseRules.trim().isEmpty) {
      return const Text(
        'No house rules listed.',
        style: TextStyle(color: kMuted, fontSize: 13),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (chips.isNotEmpty) Wrap(spacing: 8, runSpacing: 4, children: chips),
        if (p.houseRules.trim().isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            p.houseRules,
            style: const TextStyle(fontSize: 13, height: 1.55, color: kMuted),
          ),
        ],
      ],
    );
  }
}
