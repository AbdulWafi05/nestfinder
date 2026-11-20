import 'package:flutter/material.dart';

import 'profile_service.dart';
import 'strings.dart';
import 'theme.dart';
import 'ui_bits.dart';

/// View-only profile of a property owner, opened from a listing's detail page.
/// It shows public / business details only (never ID number, birthday, gender
/// or home address). Opening it counts as one "profile visit" for the landlord.
class LandlordProfilePage extends StatefulWidget {
  final String landlordId;

  /// What the listing itself already says about the owner. Used as a fallback
  /// when the profile cannot be loaded.
  final String? fallbackName, fallbackPhone, fallbackEmail;
  const LandlordProfilePage(
    this.landlordId, {
    super.key,
    this.fallbackName,
    this.fallbackPhone,
    this.fallbackEmail,
  });

  @override
  State<LandlordProfilePage> createState() => _LandlordProfilePageState();
}

class _LandlordProfilePageState extends State<LandlordProfilePage> {
  late final Future<LandlordPublic?> _f =
      ProfileService.loadLandlordPublic(widget.landlordId);

  @override
  void initState() {
    super.initState();
    ProfileService.recordProfileVisit(widget.landlordId);
  }

  Widget _row(IconData icon, String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: context.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 11.5, color: kMuted)),
                const SizedBox(height: 2),
                SelectableText(value, style: const TextStyle(fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.tr('landlord_profile'))),
    body: PageBody(
      child: FutureBuilder<LandlordPublic?>(
        future: _f,
        builder: (_, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final d = s.data;
          final shown = (d?.businessName.trim().isNotEmpty ?? false)
              ? d!.businessName
              : (d?.name.trim().isNotEmpty ?? false)
              ? d!.name
              : ((widget.fallbackName ?? '').trim().isEmpty
                    ? 'Landlord'
                    : widget.fallbackName!);
          final phone = (d?.businessPhone.isNotEmpty ?? false)
              ? d!.businessPhone
              : (widget.fallbackPhone ?? '');
          final email = (d?.businessEmail.isNotEmpty ?? false)
              ? d!.businessEmail
              : (widget.fallbackEmail ?? '');
          final place = [d?.city ?? '', d?.region ?? '']
              .where((x) => x.trim().isNotEmpty)
              .join(', ');
          final hasAbout = (d?.bio.trim().isNotEmpty ?? false);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: kPrimary,
                    child: Text(
                      shown[0].toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(shown, style: kHead),
                        const SizedBox(height: 2),
                        Text(
                          [
                            'Property owner',
                            if (d != null && d.listings > 0)
                              '${d.listings} listing${d.listings == 1 ? '' : 's'}',
                          ].join(' · '),
                          style: const TextStyle(fontSize: 12.5, color: kMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (hasAbout) ...[
                const SizedBox(height: 20),
                SectionLabel(context.tr('about').toUpperCase()),
                Text(d!.bio, style: const TextStyle(fontSize: 14, height: 1.45)),
              ],
              const SizedBox(height: 12),
              SectionLabel(context.tr('contact_details').toUpperCase()),
              _row(Icons.phone_outlined, 'Phone', phone),
              _row(Icons.email_outlined, 'Email', email),
              _row(Icons.language_rounded, 'Website', d?.website ?? ''),
              _row(Icons.place_outlined, 'Address', d?.businessAddress ?? ''),
              _row(Icons.location_city_rounded, 'Location', place),
              _row(Icons.schedule_rounded, 'Operating hours', d?.operatingHours ?? ''),
              if (d == null && phone.isEmpty && email.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    context.tr('no_profile_details'),
                    style: const TextStyle(color: kMuted),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
