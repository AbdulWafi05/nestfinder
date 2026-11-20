import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'booking_details.dart';
import 'landlord_listing_pages.dart' show LandlordRequestsPage;
import 'notification_service.dart';
import 'profile_service.dart';
import 'property_detail_page.dart';

/// Tells the notification list where a tapped alert should go. Called once
/// from the home screen, next to registerChatOpener().
void registerNotificationOpeners() {
  openBookingById = _openBooking;
  openPropertyById = _openProperty;
}

void _say(String text) => appMessenger.currentState?.showSnackBar(
  SnackBar(behavior: SnackBarBehavior.floating, content: Text(text)),
);

/// Landlord + request still waiting -> the Requests screen (to approve or
/// reject). Everything else -> the booking details.
Future<void> _openBooking(String id) async {
  final nav = appNavKey.currentState;
  if (nav == null) return;
  final db = sb.Supabase.instance.client;
  Map<String, dynamic>? row;
  try {
    row = await db
        .from('bookings')
        .select('*, properties(landlord_id, property_type), booking_installments(*)')
        .eq('id', id)
        .maybeSingle();
  } catch (_) {
    try {
      row = await db.from('bookings').select('*').eq('id', id).maybeSingle();
    } catch (_) {}
  }
  if (row == null) {
    _say('This booking is no longer available');
    return;
  }
  final b = Booking.fromMap(row);
  final owner = row['properties'] is Map
      ? (row['properties'] as Map)['landlord_id']
      : null;
  final seller = owner != null && owner == db.auth.currentUser?.id;
  if (seller && b.status == 'pending') {
    await nav.push(
      MaterialPageRoute<void>(builder: (_) => const LandlordRequestsPage()),
    );
    return;
  }
  final ctx = nav.overlay?.context;
  if (ctx == null) return;
  await showBookingDetails(ctx, b, seller: seller);
}

Future<void> _openProperty(String id) async {
  final nav = appNavKey.currentState;
  if (nav == null) return;
  final p = await ProfileService.getProperty(id);
  if (p == null) {
    _say('This listing is no longer available');
    return;
  }
  await nav.push(MaterialPageRoute<void>(builder: (_) => PropertyDetailPage(p)));
}
