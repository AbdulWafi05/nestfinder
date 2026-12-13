import 'package:flutter/material.dart';

import 'auth_pages.dart' show BusyButton, UField;
import 'auth_service.dart' show AuthException;
import 'dialogs.dart';
import 'home_pages.dart' show toast;
import 'profile_service.dart';
import 'skeleton.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';
import 'validators.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;

/// Malaysian states and federal territories (used by Edit profile and addresses).
const kMyRegions = [
  'Johor',
  'Kedah',
  'Kelantan',
  'Melaka',
  'Negeri Sembilan',
  'Pahang',
  'Perak',
  'Perlis',
  'Pulau Pinang',
  'Sabah',
  'Sarawak',
  'Selangor',
  'Terengganu',
  'Kuala Lumpur',
  'Labuan',
  'Putrajaya',
];

const _labels = ['Home', 'Work', 'Other'];

String _labelText(BuildContext c, String l) => switch (l) {
  'Home' => c.tr('addr_home'),
  'Work' => c.tr('addr_work'),
  _ => c.tr('addr_other'),
};

IconData _labelIcon(String l) => switch (l) {
  'Home' => Icons.home_outlined,
  'Work' => Icons.work_outline_rounded,
  _ => Icons.place_outlined,
};

// ======================= My Addresses =======================
class AddressesPage extends StatefulWidget {
  const AddressesPage({super.key});
  @override
  State<AddressesPage> createState() => _AddressesPageState();
}

class _AddressesPageState extends State<AddressesPage> {
  List<UserAddress> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ProfileService.loadAddresses();
      if (mounted) setState(() => _items = list);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openForm([UserAddress? a]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddressFormPage(existing: a, isFirst: _items.isEmpty),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _makeDefault(UserAddress a) async {
    try {
      await ProfileService.setDefaultAddress(a.id);
      _load();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Future<void> _delete(UserAddress a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('addr_delete_q')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(ctx.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(ctx.tr('delete_btn')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ProfileService.deleteAddress(a.id);
      if (!mounted) return;
      toast(context, context.tr('addr_deleted'));
      _load();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  Widget _card(UserAddress a) {
    final place = [a.city, a.postcode, a.region].where((s) => s.isNotEmpty).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: context.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: a.isDefault ? context.accent : context.line),
        ),
        child: InkWell(
          onTap: () => _openForm(a),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 4, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_labelIcon(a.label), color: context.accent),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            _labelText(context, a.label),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (a.isDefault) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: context.accent.withAlpha(30),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                context.tr('addr_default'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: context.accent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (a.recipient.isNotEmpty || a.phone.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          [a.recipient, a.phone].where((s) => s.isNotEmpty).join(' · '),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(a.line, style: const TextStyle(fontSize: 13, height: 1.35)),
                      if (place.isNotEmpty)
                        Text(
                          place,
                          style: const TextStyle(fontSize: 12.5, color: kMuted, height: 1.35),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded),
                  onSelected: (v) {
                    if (v == 'edit') _openForm(a);
                    if (v == 'default') _makeDefault(a);
                    if (v == 'delete') _delete(a);
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(value: 'edit', child: Text(ctx.tr('addr_edit'))),
                    if (!a.isDefault)
                      PopupMenuItem(value: 'default', child: Text(ctx.tr('addr_set_default'))),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        ctx.tr('delete_btn'),
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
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
    appBar: AppBar(title: Text(context.tr('addr_title'))),
    body: PageBody(
      child: Column(
        children: [
          Expanded(
            child: _loading
                ? const SkeletonList(thumb: false, count: 4)
                : _error != null
                ? ErrorState(_error!, _load)
                : _items.isEmpty
                ? EmptyState(Icons.location_off_outlined, context.tr('addr_empty'))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    children: [for (final a in _items) _card(a)],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: FilledButton.icon(
              onPressed: _loading ? null : () => _openForm(),
              icon: const Icon(Icons.add_location_alt_outlined, size: 20),
              label: Text(context.tr('addr_add')),
            ),
          ),
        ],
      ),
    ),
  );
}

// ======================= Add / edit address =======================
class AddressFormPage extends StatefulWidget {
  final UserAddress? existing;
  final bool isFirst;
  const AddressFormPage({super.key, this.existing, this.isFirst = false});
  @override
  State<AddressFormPage> createState() => _AddressFormPageState();
}

class _AddressFormPageState extends State<AddressFormPage> {
  final _form = GlobalKey<FormState>();
  final _recipient = TextEditingController();
  final _phone = TextEditingController();
  final _line = TextEditingController();
  final _city = TextEditingController();
  final _postcode = TextEditingController();
  String _label = 'Home';
  String? _region;
  bool _default = false, _busy = false, _dirty = false;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    if (a != null) {
      _label = _labels.contains(a.label) ? a.label : 'Other';
      _recipient.text = a.recipient;
      _phone.text = a.phone;
      _line.text = a.line;
      _city.text = a.city;
      _postcode.text = a.postcode;
      _region = kMyRegions.contains(a.region) ? a.region : null;
      _default = a.isDefault;
    } else {
      _default = widget.isFirst; // the first address is always the default
    }
  }

  @override
  void dispose() {
    for (final c in [_recipient, _phone, _line, _city, _postcode]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => clean(v).isEmpty ? context.tr('required') : null;

  String? _name(String? v) =>
      clean(v).isEmpty ? context.tr('required') : vName(v, what: 'Name');

  String? _len(String? v, int max) =>
      clean(v).isEmpty ? context.tr('required') : vLength(v, min: 3, max: max, what: 'This field');

  Future<void> _save() async {
    if (!_form.currentState!.validate()) {
      toast(context, context.tr('fix_errors'));
      return;
    }
    final go = await confirmDialog(
      context,
      title: context.tr('cfm_save_address'),
      icon: Icons.location_on_outlined,
      confirm: context.tr('cfm_save'),
      cancel: context.tr('cancel'),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SummaryRow(context.tr('addr_recipient'), clean(_recipient.text)),
          SummaryRow(context.tr('phone'), clean(_phone.text)),
          SummaryRow(context.tr('addr_line'), clean(_line.text)),
          SummaryRow(
            context.tr('city'),
            '${clean(_city.text)}, ${_postcode.text.trim()} ${_region ?? ''}',
          ),
        ],
      ),
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      await ProfileService.saveAddress(
        id: widget.existing?.id,
        makeDefault: _default,
        fields: {
          'label': _label,
          'recipient': clean(_recipient.text),
          'phone': clean(_phone.text),
          'address_line': clean(_line.text),
          'city': clean(_city.text),
          'region': _region ?? '',
          'postcode': _postcode.text.trim(),
        },
      );
      if (!mounted) return;
      _dirty = false;
      toast(context, context.tr('addr_saved'));
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    // An existing default cannot be switched off here: pick another one as default.
    final lockDefault = widget.isFirst || (editing && widget.existing!.isDefault);
    return UnsavedGuard(
      dirty: _dirty && !_busy,
      child: Scaffold(
      appBar: AppBar(title: Text(context.tr(editing ? 'addr_edit' : 'addr_add'))),
      body: PageBody(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: Form(
            key: _form,
            onChanged: () {
              if (!_dirty) setState(() => _dirty = true);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('addr_label'),
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final l in _labels)
                      ChoiceChip(
                        avatar: Icon(_labelIcon(l), size: 18),
                        label: Text(_labelText(context, l)),
                        selected: _label == l,
                        onSelected: (_) => setState(() => _label = l),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                UField(
                  controller: _recipient,
                  hint: context.tr('addr_recipient'),
                  maxLength: 80,
                  capitalization: TextCapitalization.words,
                  validator: _name,
                ),
                const SizedBox(height: 6),
                UField(
                  controller: _phone,
                  hint: context.tr('phone'),
                  type: TextInputType.phone,
                  maxLength: 20,
                  validator: (v) =>
                      vPhone(v) == null ? null : context.tr('invalid_phone'),
                ),
                const SizedBox(height: 6),
                UField(
                  controller: _line,
                  hint: context.tr('addr_line'),
                  maxLines: 2,
                  maxLength: 200,
                  validator: (v) => _len(v, 200),
                ),
                const SizedBox(height: 6),
                UField(
                  controller: _city,
                  hint: context.tr('city'),
                  maxLength: 60,
                  capitalization: TextCapitalization.words,
                  validator: (v) => _len(v, 60),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use
                  value: _region,
                  hint: Text(context.tr('region')),
                  validator: (v) => v == null ? context.tr('required') : null,
                  items: [
                    for (final r in kMyRegions) DropdownMenuItem(value: r, child: Text(r)),
                  ],
                  onChanged: (v) => setState(() => _region = v),
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                UField(
                  controller: _postcode,
                  hint: context.tr('addr_postcode'),
                  type: TextInputType.number,
                  maxLength: 5,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) =>
                      vPostcodeMY(v) == null ? null : context.tr('addr_postcode_bad'),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.tr('addr_make_default'),
                    style: const TextStyle(fontSize: 14),
                  ),
                  value: _default,
                  onChanged: lockDefault ? null : (v) => setState(() => _default = v),
                ),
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
}
