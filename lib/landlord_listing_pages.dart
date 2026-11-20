import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'admin_pages.dart' show askReason;
import 'auth_pages.dart' show UField, BusyButton, vEmail;
import 'auth_service.dart' show AuthException;
import 'booking_details.dart';
import 'dialogs.dart';
import 'landlord_listing_service.dart';
import 'lifestyle.dart';
import 'profile_service.dart';
import 'property_detail_page.dart';
import 'rental_service.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';
import 'validators.dart';

void _snack(BuildContext c, String m) => ScaffoldMessenger.of(
  c,
).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

const _types = [
  'Condominium',
  'Apartment',
  'House',
  'Room',
  'Studio',
  'Townhouse',
];
const _furnishing = ['Unfurnished', 'Partially furnished', 'Furnished'];
const _campus = LatLng(
  1.8582,
  103.0850,
); // default map centre (Batu Pahat / UTHM)

// ====================================================================
// "Listings" tab: the landlord's own properties
// ====================================================================
class LandlordListingsPage extends StatefulWidget {
  const LandlordListingsPage({super.key});
  @override
  State<LandlordListingsPage> createState() => _LandlordListingsPageState();
}

class _LandlordListingsPageState extends State<LandlordListingsPage> {
  List<MyListing> _all = [];
  bool _loading = true;
  String? _error;
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await LandlordListingService.myListings();
      if (!mounted) return;
      setState(() {
        _all = r;
        _loading = false;
        _error = null;
      });
    } on AuthException catch (e) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = e.message;
        });
    }
  }

  Future<void> _add() async {
    final posted = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const CreateListingPage()));
    if (posted == true) _load();
  }

  Future<void> _toggle(MyListing m) async {
    // Hiding a listing takes it out of search at once, so ask first.
    if (m.property.available) {
      final ok = await confirmDialog(
        context,
        title: 'Hide this listing?',
        icon: Icons.visibility_off_outlined,
        confirm: 'Hide',
        body: Text(
          '"${m.property.title}" will not show in search until you show it again.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, height: 1.45),
        ),
      );
      if (!ok || !mounted) return;
    }
    try {
      await LandlordListingService.setAvailable(
        m.property.id,
        !m.property.available,
      );
      _load();
    } on AuthException catch (e) {
      if (mounted) _snack(context, e.message);
    }
  }

  Future<void> _delete(MyListing m) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this listing?',
      icon: Icons.delete_outline_rounded,
      confirm: 'Delete',
      body: Text(
        '"${m.property.title}" will be removed for good.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok) return;
    try {
      await LandlordListingService.delete(m.property.id);
      _load();
    } on AuthException catch (e) {
      if (mounted) _snack(context, e.message);
    }
  }

  Widget _card(MyListing m) {
    final p = m.property;
    final (label, color) =
        !m.approved && m.rejectionReason != null
            ? ('Rejected', const Color(0xFFDC2626))
            : !m.approved
            ? ('Pending review', const Color(0xFFD97706))
            : p.available
            ? ('Available', const Color(0xFF16A34A))
            : ('Unavailable', kMuted);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.line),
      ),
      child: Column(
        children: [
          InkWell(
            onTap:
                () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => PropertyDetailPage(p)),
                ),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: PropertyThumb(p.imageUrl),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        p.city,
                        style: const TextStyle(fontSize: 11.5, color: kMuted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${money(p.price)} / month',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: context.accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${p.type} · ${p.bedrooms} Bed · ${p.bathrooms} Bath',
                        style: const TextStyle(fontSize: 11.5, color: kMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withAlpha(30),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              if (m.approved)
                TextButton(
                  onPressed: () => _toggle(m),
                  child: Text(
                    p.available ? 'Mark unavailable' : 'Mark available',
                  ),
                ),
              IconButton(
                tooltip: 'Delete',
                onPressed: () => _delete(m),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          if (!m.approved && m.rejectionReason != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
                child: Text(
                  'Reason: ${m.rejectionReason}',
                  style: const TextStyle(fontSize: 12.5, color: Color(0xFFDC2626)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final shown =
        _all
            .where(
              (m) =>
                  q.isEmpty ||
                  m.property.title.toLowerCase().contains(q) ||
                  m.property.city.toLowerCase().contains(q),
            )
            .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('My listings'), centerTitle: true),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: kPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Listing'),
      ),
      body: PageBody(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search your listings',
                  prefixIcon: const Icon(Icons.search_rounded),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: context.line),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                ErrorState(_error!, () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _load();
                })
              else if (shown.isEmpty)
                const EmptyState(
                  Icons.apartment_rounded,
                  'No listings yet. Tap "Add Listing" to post your first property.',
                )
              else
                for (final m in shown) _card(m),
            ],
          ),
        ),
      ),
    );
  }
}

// ====================================================================
// Create property (form -> Preview -> Posting Listing -> thank-you)
// ====================================================================
class CreateListingPage extends StatefulWidget {
  const CreateListingPage({super.key});
  @override
  State<CreateListingPage> createState() => _CreateListingPageState();
}

class _CreateListingPageState extends State<CreateListingPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _size = TextEditingController();
  final _price = TextEditingController();
  final _cName = TextEditingController();
  final _cPhone = TextEditingController();
  final _cWa = TextEditingController();
  final _cEmail = TextEditingController();
  final _rules = TextEditingController();
  final Map<String, int> _life = {};

  String _type = _types.first, _furnished = _furnishing.first;
  int _beds = 1, _baths = 1;
  final Set<String> _amen = {};
  final List<PlatformFile> _photos = [];
  PlatformFile? _video;
  LatLng? _pin;
  bool _busy = false, _dirty = false;

  @override
  void initState() {
    super.initState();
    _cEmail.text = sb.Supabase.instance.client.auth.currentUser?.email ?? '';
    ProfileService.loadProfile()
        .then((d) {
          if (!mounted) return;
          if (_cName.text.isEmpty) {
            _cName.text =
                d.businessName.isNotEmpty
                    ? d.businessName
                    : (d.fullName.isNotEmpty ? d.fullName : d.username);
          }
          if (_cPhone.text.isEmpty) _cPhone.text = d.phone;
          if (_city.text.isEmpty) _city.text = d.city;
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _desc,
      _address,
      _city,
      _size,
      _price,
      _cName,
      _cPhone,
      _cWa,
      _cEmail,
      _rules,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _req(String? v) => vRequired(v);
  String? _num(String? v) => vPrice(v);

  Future<void> _pickPhotos() async {
    final res = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (res == null || !mounted) return;
    for (final f in res.files) {
      if (f.size > 5 * 1024 * 1024) {
        _snack(context, '${f.name} is larger than 5 MB');
      } else if (_photos.length >= 10) {
        _snack(context, 'You can add up to 10 photos');
        break;
      } else {
        _photos.add(f);
      }
    }
    setState(() {});
  }

  Future<void> _pickVideo() async {
    final res = await FilePicker.platform.pickFiles(
      withData: true, // bytes are needed for upload (also works on web)
      type: FileType.custom,
      allowedExtensions: ['mp4', 'mov', 'webm'],
    );
    final f = res?.files.firstOrNull;
    if (f == null || !mounted) return;
    if (f.size > kMaxListingVideoBytes) {
      _snack(context, '${f.name} is larger than 50 MB');
      return;
    }
    setState(() => _video = f);
  }

  Map<String, dynamic> _fields() => {
    'title': clean(_title.text),
    'description': clean(_desc.text),
    'address': _address.text.trim(),
    'city': _city.text.trim(),
    'property_type': _type,
    'price': double.parse(_price.text.trim()),
    'bedrooms': _beds,
    'bathrooms': _baths,
    'size_sqm': double.tryParse(_size.text.trim()),
    'furnished': _furnished,
    'amenities': _amen.toList(),
    'house_rules': clean(_rules.text),
    'lifestyle': _life,
    'latitude': _pin?.latitude,
    'longitude': _pin?.longitude,
    'contact_name': clean(_cName.text),
    'contact_phone': clean(_cPhone.text),
    'contact_whatsapp': clean(_cWa.text),
    'contact_email': clean(_cEmail.text),
  };

  bool _valid() {
    if (!_form.currentState!.validate()) {
      _snack(context, 'Please fix the highlighted fields');
      return false;
    }
    if (_photos.isEmpty) {
      _snack(context, 'Please add at least one photo');
      return false;
    }
    return true;
  }

  /// A fake Property built from the form so the detail page can preview it.
  Property _asProperty() => Property.fromMap({
    ..._fields(),
    'id': 'preview',
    'created_at': DateTime.now().toIso8601String(),
    'is_available': true,
    'image_url': null,
    'images': <String>[],
  });

  Future<void> _preview() async {
    if (!_valid()) return;
    // Photos are not uploaded yet, so the preview shows the real data
    // with a placeholder picture.
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => PropertyDetailPage(
              _asProperty(),
              preview: true,
              previewPhotos: [
                for (final f in _photos)
                  if (f.bytes != null) f.bytes!,
              ],
              previewVideoName: _video?.name,
              onPost: () async {
                Navigator.of(context).pop(); // close the preview
                await _post(askFirst: false);
              },
            ),
      ),
    );
  }

  Future<void> _post({bool askFirst = true}) async {
    if (!_valid()) return;
    if (askFirst) {
      final ok = await confirmDialog(
        context,
        title: 'Post this listing?',
        icon: Icons.publish_rounded,
        confirm: 'Post',
        body: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SummaryRow('Title', clean(_title.text)),
            SummaryRow('Type', _type),
            SummaryRow('Location', clean(_city.text)),
            SummaryRow('Rent', 'RM ${clean(_price.text)} / month', bold: true),
            SummaryRow('Photos', '${_photos.length}'),
            const SizedBox(height: 8),
            const Text(
              'Our team reviews every listing before it goes live for renters.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: kMuted),
            ),
          ],
        ),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      await LandlordListingService.post(
        fields: _fields(),
        photos: _photos,
        video: _video,
      );
      if (!mounted) return;
      await successDialog(
        context,
        title: 'Thanks for posting your listing!',
        message:
            'Our team will review it and it will appear for renters once approved.',
      );
      _dirty = false;
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) _snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------- small builders ----------------
  Widget _label(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 18, 0, 6),
    child: Text(
      t,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
    ),
  );

  Widget _dropdown(String v, List<String> items, ValueChanged<String> on) =>
      DropdownButtonFormField<String>(
        // ignore: deprecated_member_use
        value: v,
        isExpanded: true,
        items: [
          for (final t in items) DropdownMenuItem(value: t, child: Text(t)),
        ],
        onChanged: (x) => on(x ?? v),
        style: TextStyle(
          fontSize: 14,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      );

  Widget _intDropdown(int v, ValueChanged<int> on) =>
      DropdownButtonFormField<int>(
        // ignore: deprecated_member_use
        value: v,
        items: [
          for (var i = 0; i <= 10; i++)
            DropdownMenuItem(value: i, child: Text('$i')),
        ],
        onChanged: (x) => on(x ?? v),
        style: TextStyle(
          fontSize: 14,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      );

  Widget _map() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        height: 200,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FlutterMap(
            options: MapOptions(
              initialCenter: _pin ?? _campus,
              initialZoom: 14,
              onTap: (_, pt) => setState(() => _pin = pt),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.nestfinder',
              ),
              if (_pin != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _pin!,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Colors.red,
                        size: 38,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        _pin == null
            ? 'Tap the map to drop a pin on your property.'
            : 'Pin saved. Tap again to move it.',
        style: const TextStyle(fontSize: 11.5, color: kMuted),
      ),
    ],
  );

  Widget _videoPicker() {
    final v = _video;
    if (v == null) {
      return OutlinedButton.icon(
        onPressed: _pickVideo,
        icon: const Icon(Icons.video_call_outlined),
        label: const Text('Upload a video (optional)'),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        border: Border.all(color: context.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.videocam_rounded, color: kPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${(v.size / (1024 * 1024)).toStringAsFixed(1)} MB',
                  style: const TextStyle(fontSize: 11.5, color: kMuted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Replace',
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: _pickVideo,
          ),
          IconButton(
            tooltip: 'Remove',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => setState(() => _video = null),
          ),
        ],
      ),
    );
  }

  Widget _photoStrip() => SizedBox(
    height: 92,
    child: ListView(
      scrollDirection: Axis.horizontal,
      children: [
        InkWell(
          onTap: _pickPhotos,
          child: Container(
            width: 92,
            decoration: BoxDecoration(
              border: Border.all(color: context.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_photo_alternate_outlined, color: kMuted),
                SizedBox(height: 4),
                Text(
                  'Upload photos',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: kMuted),
                ),
              ],
            ),
          ),
        ),
        for (var i = 0; i < _photos.length; i++)
          Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child:
                      _photos[i].bytes == null
                          ? const SizedBox(width: 92, height: 92)
                          : Image.memory(
                            _photos[i].bytes!,
                            width: 92,
                            height: 92,
                            fit: BoxFit.cover,
                            cacheWidth: 300,
                          ),
                ),
                Positioned(
                  top: 2,
                  right: 2,
                  child: InkWell(
                    onTap: () => setState(() => _photos.removeAt(i)),
                    child: const CircleAvatar(
                      radius: 10,
                      backgroundColor: Colors.black54,
                      child: Icon(
                        Icons.close_rounded,
                        size: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => UnsavedGuard(
    dirty: _dirty && !_busy,
    child: Scaffold(
    appBar: AppBar(title: const Text('Create Property'), centerTitle: true),
    body: PageBody(
      child: Form(
        key: _form,
        onChanged: () {
          if (!_dirty) setState(() => _dirty = true);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
          children: [
            const Text(
              'List your property for free and reach students looking for a place to stay.',
              style: TextStyle(fontSize: 12.5, color: kMuted, height: 1.4),
            ),
            _label('Property Type'),
            _dropdown(_type, _types, (v) => setState(() => _type = v)),
            _label('Property Title'),
            UField(
              controller: _title,
              hint: 'e.g. Cozy room near UTHM',
              maxLength: 80,
              validator: (v) => vLength(v, min: 5, max: 80, what: 'Title'),
            ),
            _label('Property Description'),
            UField(
              controller: _desc,
              hint: 'Describe the place, rules, what is nearby…',
              maxLines: 5,
              maxLength: 2000,
              validator: (v) => vLength(v, min: 20, max: 2000, what: 'Description'),
            ),
            _label('Location'),
            UField(
              controller: _address,
              hint: 'Street address',
              maxLength: 200,
              validator: (v) => vLength(v, min: 5, max: 200, what: 'Address'),
            ),
            const SizedBox(height: 6),
            UField(
              controller: _city,
              hint: 'Area / city (e.g. Parit Raja)',
              maxLength: 60,
              validator: (v) => vLength(v, min: 2, max: 60, what: 'Area'),
            ),
            const SizedBox(height: 14),
            _map(),
            _label('Property Size (sqm)'),
            UField(
              controller: _size,
              hint: 'e.g. 60',
              type: TextInputType.number,
              maxLength: 6,
              validator: vSizeOptional,
            ),
            _label('Rent Price (MYR per month)'),
            UField(
              controller: _price,
              hint: 'e.g. 450',
              type: TextInputType.number,
              maxLength: 7,
              validator: _num,
            ),
            _label('Bedrooms'),
            _intDropdown(_beds, (v) => setState(() => _beds = v)),
            _label('Bathrooms'),
            _intDropdown(_baths, (v) => setState(() => _baths = v)),
            _label('Furnishing'),
            _dropdown(
              _furnished,
              _furnishing,
              (v) => setState(() => _furnished = v),
            ),
            _label('Amenities'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in kAmenityIcons.keys)
                  FilterChip(
                    label: Text(a, style: const TextStyle(fontSize: 12)),
                    selected: _amen.contains(a),
                    onSelected:
                        (on) =>
                            setState(() => on ? _amen.add(a) : _amen.remove(a)),
                  ),
              ],
            ),
            _label('House rules'),
            const Text(
              'Optional. Tap what describes your house. Students are shown how well they match.',
              style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
            ),
            for (final q in kLifestyleQs) ...[
              const SizedBox(height: 10),
              Text(q.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < q.house.length; i++)
                    ChoiceChip(
                      label: Text(q.house[i], style: const TextStyle(fontSize: 12)),
                      selected: _life[q.key] == i,
                      onSelected: (on) => setState(() {
                        if (on) {
                          _life[q.key] = i;
                        } else {
                          _life.remove(q.key);
                        }
                      }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            UField(
              controller: _rules,
              hint: 'Other rules (e.g. no loud music after 10 pm, shoes off indoors)',
              maxLines: 3,
              maxLength: 500,
            ),
            _label('Photos (up to 10)'),
            _photoStrip(),
            _label('Video tour'),
            const Text(
              'A short walkthrough helps renters decide faster. MP4, MOV or WebM, up to 50 MB.',
              style: TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
            ),
            const SizedBox(height: 8),
            _videoPicker(),
            _label('Contact Information'),
            UField(
              controller: _cName,
              hint: 'Name / business name',
              maxLength: 80,
              validator: (v) => vName(v, what: 'Contact name'),
            ),
            const SizedBox(height: 6),
            UField(
              controller: _cPhone,
              hint: 'Phone',
              type: TextInputType.phone,
              maxLength: 20,
              validator: (v) => vPhone(v),
            ),
            const SizedBox(height: 6),
            UField(
              controller: _cWa,
              hint: 'WhatsApp (e.g. 60123456789)',
              type: TextInputType.phone,
              maxLength: 20,
              validator: vWhatsapp,
            ),
            const SizedBox(height: 6),
            UField(
              controller: _cEmail,
              hint: 'Email',
              type: TextInputType.emailAddress,
              maxLength: 254,
              validator: vEmail,
            ),
            const SizedBox(height: 28),
            BusyButton(busy: _busy, label: 'Posting Listing', onPressed: _post),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _busy ? null : _preview,
              child: const Text('Preview'),
            ),
          ],
        ),
      ),
    ),
    ),
  );
}

// ====================================================================
// "Requests" tab: bookings on my properties
// ====================================================================
class LandlordRequestsPage extends StatelessWidget {
  const LandlordRequestsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Requests'), centerTitle: true),
    body: const _BookingsList(),
  );
}

class _BookingsList extends StatefulWidget {
  const _BookingsList();
  @override
  State<_BookingsList> createState() => _BookingsListState();
}

class _BookingsListState extends State<_BookingsList> {
  late Future<List<Booking>> _f = ProfileService.loadSales();
  String? _busyId;

  void _reload() => setState(() => _f = ProfileService.loadSales());

  /// Landlord approves a booking that is "Pending Reviewed" (the customer paid
  /// online, or says they paid directly). Customer is notified.
  Future<void> _approve(Booking b) async {
    final ok = await confirmDialog(
      context,
      title: 'Approve this request?',
      icon: Icons.check_circle_outline_rounded,
      confirm: 'Approve',
      body: Text(
        b.paidOnline
            ? 'The customer already paid ${money(b.amount)} online for booking '
                '${b.reference}. Approving confirms the booking.'
            : 'Confirm that you received ${money(b.amount)} for booking ${b.reference}. '
                'The customer is told their payment was confirmed.',
        textAlign: TextAlign.center,
      ),
    );
    if (!ok || !mounted) return;
    setState(() => _busyId = b.id);
    try {
      await RentalService.landlordMarkPaid(b.id);
      if (!mounted) return;
      _snack(context, 'Approved. The customer was notified.');
      _reload();
    } on AuthException catch (e) {
      if (mounted) _snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  /// Landlord rejects (cancels) a pending request and tells the customer why.
  /// If the customer paid ONLINE, the payment is refunded on Stripe first.
  Future<void> _reject(Booking b) async {
    final reason = await askReason(
      context,
      title: 'Reject this request?',
      message: b.paidOnline
          ? 'The booking is cancelled, the customer is refunded ${money(b.amount)} '
              'and told why.'
          : 'The booking is cancelled and the customer is told why.',
      hint: 'Reason for the customer',
      confirm: 'Reject',
    );
    if (reason == null || !mounted) return;
    setState(() => _busyId = b.id);
    try {
      await RentalService.landlordCancel(
        b.id,
        paid: b.paidOnline,
        reason: reason,
      );
      if (!mounted) return;
      _snack(
        context,
        b.paidOnline
            ? 'Rejected and refunded. The customer was notified.'
            : 'Rejected. The customer was notified.',
      );
      _reload();
    } on AuthException catch (e) {
      if (mounted) _snack(context, e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async => _reload(),
    child: FutureBuilder<List<Booking>>(
      future: _f,
      builder: (_, s) {
        if (s.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (s.hasError) {
          return ListView(
            children: [ErrorState('Could not load bookings', _reload)],
          );
        }
        // Only requests that still wait for an answer. Once the landlord
        // approves or rejects one it leaves this list (approved bookings and
        // their monthly payments stay under Selling > Sales).
        final rows = (s.data ?? []).where((b) => b.status == 'pending').toList();
        if (rows.isEmpty) {
          return ListView(
            children: const [
              EmptyState(Icons.event_available_rounded, 'No pending requests'),
            ],
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final b = rows[i];
            final busy = _busyId == b.id;
            return Material(
              color: context.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: context.line),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => showBookingDetails(context, b, seller: true),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              b.title,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(width: 8),
                          BookingStatusChip(b),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${b.reference} · from ${fmtDate(context.lang, b.startDate)} · ${b.months} mo',
                        style: const TextStyle(fontSize: 12, color: kMuted),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            money(b.amount),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const Spacer(),
                          const Text(
                            'View details',
                            style: TextStyle(fontSize: 12, color: kMuted),
                          ),
                          const Icon(Icons.chevron_right_rounded, size: 18, color: kMuted),
                        ],
                      ),
                      if (b.monthlyPending) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${1 + b.installments.where((i) => i.paid).length} of '
                          '${b.installments.length + 1} months paid',
                          style: const TextStyle(fontSize: 12, color: kMuted),
                        ),
                      ],
                      if (b.status == 'cancelled' && b.cancelReason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Reason: ${b.cancelReason}',
                          style: const TextStyle(fontSize: 12, color: kMuted),
                        ),
                      ],
                      // Only a pending request can be approved or rejected.
                      if (b.status == 'pending') ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 38),
                                  foregroundColor: Colors.red,
                                  side: const BorderSide(color: Colors.red),
                                ),
                                onPressed: busy ? null : () => _reject(b),
                                icon: const Icon(Icons.close_rounded, size: 18),
                                label: const Text('Reject'),
                              ),
                            ),
                            if (b.underReview) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 38),
                                    backgroundColor: const Color(0xFF16A34A),
                                  ),
                                  onPressed: busy ? null : () => _approve(b),
                                  icon: const Icon(Icons.check_rounded, size: 18),
                                  label: const Text('Approve'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ),
  );
}
