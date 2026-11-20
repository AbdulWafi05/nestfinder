import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:url_launcher/url_launcher.dart';

import 'auth_service.dart' show AuthException;
import 'profile_service.dart';
import 'rental_flow.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';
import 'chat_pages.dart' show startChat;
import 'housemate_pages.dart';
import 'landlord_profile_page.dart';
import 'video_widgets.dart';

/// Amenity name -> icon. Shared with the landlord "create listing" form.
const Map<String, IconData> kAmenityIcons = {
  'TV': Icons.tv_rounded,
  'Wifi': Icons.wifi_rounded,
  'AC': Icons.ac_unit_rounded,
  'Refrigerator': Icons.kitchen_rounded,
  'Dryer': Icons.dry_cleaning_rounded,
  'Cloth Rack': Icons.checkroom_rounded,
  'Washing Machine': Icons.local_laundry_service_rounded,
  'Heater': Icons.whatshot_rounded,
  'Safe': Icons.lock_outline_rounded,
  'Electric Fan': Icons.air_rounded,
  'Oven': Icons.microwave_rounded,
  'Microwave': Icons.microwave_rounded,
  'Stove': Icons.outdoor_grill_rounded,
  'Pots and Pans': Icons.soup_kitchen_rounded,
  'Rice Cooker': Icons.rice_bowl_rounded,
  'Plates and Bowls': Icons.restaurant_rounded,
  'Toaster': Icons.bakery_dining_rounded,
  'Cutlery and Utensils': Icons.restaurant_menu_rounded,
  'Electric Kettle': Icons.local_cafe_outlined,
};

void openPropertyDetail(BuildContext context, Property p) => Navigator.of(
  context,
).push(MaterialPageRoute(builder: (_) => PropertyDetailPage(p)));

/// Full detail page. With [preview] = true (landlord, before posting) the
/// bottom bar becomes a "Posting Listing" button that runs [onPost].
class PropertyDetailPage extends StatefulWidget {
  final Property p;
  final bool preview;
  final Future<void> Function()? onPost;
  final List<Uint8List> previewPhotos;
  final String? previewVideoName; // preview only: a video chosen but not uploaded yet

  /// Admin review: no rent / like / chat / call, only Approve,
  /// Reject and Remove (whichever apply). Each returns true when it went through.
  final Future<bool> Function()? onApprove, onReject, onRemove;
  const PropertyDetailPage(
    this.p, {
    super.key,
    this.preview = false,
    this.onPost,
    this.previewPhotos = const [],
    this.previewVideoName,
    this.onApprove,
    this.onReject,
    this.onRemove,
  });

  @override
  State<PropertyDetailPage> createState() => _PropertyDetailPageState();
}

class _PropertyDetailPageState extends State<PropertyDetailPage> {
  int _tab = 0, _photo = 0;
  bool _fav = false, _posting = false;

  Property get p => widget.p;
  bool get _adminReview =>
      widget.onApprove != null ||
      widget.onReject != null ||
      widget.onRemove != null;
  bool get _isOwner =>
      p.landlordId != null &&
      p.landlordId == sb.Supabase.instance.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    if (!widget.preview && !_adminReview) {
      // One listing click for the landlord's Insights (the database ignores the
      // owner's own clicks and repeats within 30 minutes).
      if (!_isOwner) ProfileService.recordPropertyView(p.id);
      ProfileService.favoriteIds()
          .then((ids) {
            if (mounted) setState(() => _fav = ids.contains(p.id));
          })
          .catchError((_) {});
    }
  }

  Future<void> _toggleFav() async {
    if (widget.preview) return;
    final on = !_fav;
    setState(() => _fav = on);
    try {
      await ProfileService.setFavorite(p.id, on);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _fav = !on);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _post() async {
    setState(() => _posting = true);
    try {
      await widget.onPost?.call();
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _review(Future<bool> Function() action) async {
    setState(() => _posting = true);
    try {
      final done = await action();
      if (done && mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  String get _digits =>
      (p.contactWhatsapp ?? '').replaceAll(RegExp(r'[^0-9]'), '');

  // ---------------- pieces ----------------
  Widget _gallery() {
    final imgs = p.gallery;
    final mem = widget.previewPhotos;
    final count = mem.isNotEmpty ? mem.length : imgs.length;
    return SizedBox(
      height: 220,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (count == 0)
              const PropertyThumb(null)
            else
              PageView.builder(
                itemCount: count,
                onPageChanged: (i) => setState(() => _photo = i),
                itemBuilder:
                    (_, i) =>
                        mem.isNotEmpty
                            ? Image.memory(
                              mem[i],
                              fit: BoxFit.cover,
                              cacheWidth: 900,
                            )
                            : PropertyThumb(imgs[i]),
              ),
            if (count > 1)
              Positioned(
                right: 10,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_photo + 1}/$count',
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// "Watch video" card under the photos (listing video).
  Widget _videoCard() {
    final url = p.videoUrl;
    if (url == null && widget.previewVideoName == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: url == null ? null : () => openVideo(context, url, title: p.title),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: kGradient,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Watch the video tour',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      url == null
                          ? '${widget.previewVideoName} (uploads when you post)'
                          : 'See the place before you visit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconBox(IconData i, String t) => Expanded(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(i, size: 18, color: kMuted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            t,
            style: const TextStyle(fontSize: 12.5),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );

  /// Opens the landlord's view-only profile (not in preview / admin review).
  bool get _canViewLandlord =>
      !widget.preview && !_adminReview && p.landlordId != null;

  void _openLandlordProfile() => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => LandlordProfilePage(
        p.landlordId!,
        fallbackName: p.contactName,
        fallbackPhone: p.contactPhone,
        fallbackEmail: p.contactEmail,
      ),
    ),
  );

  Widget _landlordCard() {
    final name =
        (p.contactName ?? '').trim().isEmpty ? 'Landlord' : p.contactName!;
    return Material(
      color: context.soft,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _canViewLandlord ? _openLandlordProfile : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: kPrimary.withAlpha(30),
            child: Text(
              name[0].toUpperCase(),
              style: const TextStyle(
                color: kPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  _canViewLandlord ? 'Property owner · View profile' : 'Property owner',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _canViewLandlord ? context.accent : kMuted,
                  ),
                ),
              ],
            ),
          ),
          if (!widget.preview && !_adminReview && (p.contactPhone ?? '').isNotEmpty)
            IconButton(
              tooltip: 'Call',
              icon: const Icon(Icons.phone_outlined),
              onPressed:
                  () => launchUrl(Uri(scheme: 'tel', path: p.contactPhone)),
            ),
          if (!widget.preview && !_adminReview && !_isOwner && p.landlordId != null)
            IconButton(
              tooltip: 'Chat with landlord',
              icon: Icon(Icons.chat_bubble_rounded, color: context.accent),
              onPressed: () => startChat(
                context,
                landlordId: p.landlordId!,
                propertyId: p.id,
                title: name,
                subtitle: p.title,
              ),
            ),
          if (!widget.preview && !_adminReview && _digits.isNotEmpty)
            IconButton(
              tooltip: 'WhatsApp',
              icon: const Icon(Icons.perm_phone_msg_outlined),
              onPressed:
                  () => launchUrl(
                    Uri.parse('https://wa.me/$_digits'),
                    mode: LaunchMode.externalApplication,
                  ),
            ),
        ],
          ),
        ),
      ),
    );
  }

  Widget _tabs() => Row(
    children: [
      for (final (i, t) in ['Description', 'Property Detail'].indexed)
        Expanded(
          child: InkWell(
            onTap: () => setState(() => _tab = i),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: _tab == i ? context.accent : context.line,
                    width: _tab == i ? 2 : 1,
                  ),
                ),
              ),
              child: Text(
                t,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: _tab == i ? context.accent : kMuted,
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _h(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
    child: Text(t, style: kSub),
  );

  Widget _amenities() {
    if (p.amenities.isEmpty) {
      return const Text(
        'No amenities listed.',
        style: TextStyle(color: kMuted, fontSize: 13),
      );
    }
    return Wrap(
      runSpacing: 12,
      children: [
        for (final a in p.amenities)
          SizedBox(
            width: 170,
            child: Row(
              children: [
                Icon(
                  kAmenityIcons[a] ?? Icons.check_circle_outline_rounded,
                  size: 20,
                  color: kMuted,
                ),
                const SizedBox(width: 8),
                Flexible(child: Text(a, style: const TextStyle(fontSize: 13))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _info(String k, String v) => SizedBox(
    width: 160,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: const TextStyle(fontSize: 11.5, color: kMuted)),
          const SizedBox(height: 2),
          Text(
            v,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );

  Widget _map() {
    if (p.lat == null || p.lng == null) {
      return Container(
        height: 90,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: context.soft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text(
          'No map location for this listing',
          style: TextStyle(color: kMuted, fontSize: 12.5),
        ),
      );
    }
    final pt = LatLng(p.lat!, p.lng!);
    return SizedBox(
      height: 190,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: pt,
            initialZoom: 15,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.nestfinder',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: pt,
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
    );
  }

  List<Widget> _descriptionTab() => [
    if (!widget.preview && !_adminReview && !_isOwner) HousemateMatchCard(p),
    _h('Description'),
    Text(
      p.description.trim().isEmpty
          ? 'The landlord has not added a description yet.'
          : p.description,
      style: const TextStyle(fontSize: 13, height: 1.55, color: kMuted),
    ),
    _h('Amenities'),
    _amenities(),
    _h('House rules'),
    HouseRulesView(p),
  ];

  List<Widget> _detailTab() => [
    _h('Basic information'),
    Wrap(
      children: [
        _info('Date listed', fmtDate(context.lang, p.createdAt)),
        _info('Property type', p.type),
        _info('Floor', p.floor?.toString() ?? '-'),
        _info(
          'Size',
          p.sizeSqm == null
              ? '-'
              : '${p.sizeSqm!.toStringAsFixed(p.sizeSqm! % 1 == 0 ? 0 : 1)} sqm',
        ),
        _info('Bedrooms', '${p.bedrooms}'),
        _info('Bathrooms', '${p.bathrooms}'),
        _info('Furnished', p.furnished),
        _info('Monthly rent', money(p.price)),
      ],
    ),
    _h('Map'),
    _map(),
    if ((p.address ?? '').isNotEmpty) ...[
      const SizedBox(height: 8),
      Text(p.address!, style: const TextStyle(fontSize: 12.5, color: kMuted)),
    ],
  ];

  Widget _bottomBar() {
    if (widget.preview) {
      return _barShell(
        FilledButton(
          onPressed: _posting ? null : _post,
          child:
              _posting
                  ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                  : const Text('Posting Listing'),
        ),
      );
    }
    if (_adminReview) {
      final buttons = <Widget>[
        if (widget.onRemove != null)
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
              ),
              onPressed: _posting ? null : () => _review(widget.onRemove!),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Remove'),
            ),
          ),
        if (widget.onReject != null)
          Expanded(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
              ),
              onPressed: _posting ? null : () => _review(widget.onReject!),
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Reject'),
            ),
          ),
        if (widget.onApprove != null)
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
              ),
              onPressed: _posting ? null : () => _review(widget.onApprove!),
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Approve'),
            ),
          ),
      ];
      return _barShell(
        Row(
          children: [
            for (var i = 0; i < buttons.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              buttons[i],
            ],
          ],
        ),
      );
    }
    if (_isOwner) {
      return _barShell(
        const Text(
          'This is your listing',
          textAlign: TextAlign.center,
          style: TextStyle(color: kMuted),
        ),
      );
    }
    if (!p.available) {
      return _barShell(
        const Text(
          'Currently not available',
          textAlign: TextAlign.center,
          style: TextStyle(color: kMuted),
        ),
      );
    }
    return _barShell(
      Row(
        children: [
          // Questions about dates or availability go to the landlord by chat.
          if (p.landlordId != null) ...[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => startChat(
                  context,
                  landlordId: p.landlordId!,
                  propertyId: p.id,
                  title: (p.contactName ?? '').trim().isEmpty
                      ? 'Landlord'
                      : p.contactName!,
                  subtitle: p.title,
                ),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: const Text('Message landlord'),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: FilledButton(
              onPressed:
                  () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => RentPage(p))),
              child: const Text('Rent Now'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barShell(Widget child) => Container(
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
    decoration: BoxDecoration(
      color: context.card,
      border: Border(top: BorderSide(color: context.line)),
    ),
    child: SafeArea(top: false, child: child),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      centerTitle: true,
      title: Text(
        widget.preview ? 'Preview' : (_adminReview ? 'Review listing' : 'Home Detail'),
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      actions: [
        if (!widget.preview && !_adminReview)
          IconButton(
            tooltip: 'Save',
            onPressed: _toggleFav,
            icon: Icon(
              _fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _fav ? Colors.red : null,
            ),
          ),
      ],
    ),
    bottomNavigationBar: _bottomBar(),
    body: PageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          _gallery(),
          _videoCard(),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (!widget.preview && !_adminReview) ...[
                      const SizedBox(height: 6),
                      const VerifiedBadge(compact: false),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: kMuted,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            p.city,
                            style: const TextStyle(fontSize: 12, color: kMuted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: context.line),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Column(
                  children: [
                    Text(
                      money(p.price),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      context.tr('per_month'),
                      style: const TextStyle(fontSize: 10.5, color: kMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border.symmetric(
                horizontal: BorderSide(color: context.line),
              ),
            ),
            child: Row(
              children: [
                _iconBox(Icons.apartment_rounded, p.type),
                _iconBox(Icons.bed_outlined, '${p.bedrooms} Bed'),
                _iconBox(Icons.bathtub_outlined, '${p.bathrooms} Bath'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _landlordCard(),
          const SizedBox(height: 14),
          _tabs(),
          ...(_tab == 0 ? _descriptionTab() : _detailTab()),
        ],
      ),
    ),
  );
}
