import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'lifestyle.dart';

import 'auth_service.dart' show AuthException;

// ---------------- Models ----------------
class ProfileData {
  final String username, fullName, phone, address;
  // public details
  final String marketplace, region, city, bio;
  // student's campus (profiles.campus) - the map centres on it
  final String campus;
  // private details
  final String identityNo, gender;
  final DateTime? birthday;
  // landlord business details
  final String businessName, businessRegNo, businessPhone, businessEmail;
  final String website, businessAddress, operatingHours;

  const ProfileData({
    this.username = '',
    this.fullName = '',
    this.phone = '',
    this.address = '',
    this.marketplace = 'Malaysia',
    this.region = '',
    this.city = '',
    this.bio = '',
    this.campus = '',
    this.identityNo = '',
    this.gender = '',
    this.birthday,
    this.businessName = '',
    this.businessRegNo = '',
    this.businessPhone = '',
    this.businessEmail = '',
    this.website = '',
    this.businessAddress = '',
    this.operatingHours = '',
  });

  static String _s(Map<String, dynamic>? m, String k) =>
      (m?[k] ?? '').toString();

  factory ProfileData.fromMap(Map<String, dynamic>? m) => ProfileData(
    username: _s(m, 'username'),
    fullName: _s(m, 'full_name'),
    phone: _s(m, 'phone'),
    address: _s(m, 'address'),
    marketplace:
        _s(m, 'marketplace').isEmpty ? 'Malaysia' : _s(m, 'marketplace'),
    region: _s(m, 'region'),
    city: _s(m, 'city'),
    bio: _s(m, 'bio'),
    campus: _s(m, 'campus'),
    identityNo: _s(m, 'identity_no'),
    gender: _s(m, 'gender'),
    birthday:
        m?['birthday'] == null
            ? null
            : DateTime.tryParse(m!['birthday'].toString()),
    businessName: _s(m, 'business_name'),
    businessRegNo: _s(m, 'business_reg_no'),
    businessPhone: _s(m, 'business_phone'),
    businessEmail: _s(m, 'business_email'),
    website: _s(m, 'website'),
    businessAddress: _s(m, 'business_address'),
    operatingHours: _s(m, 'operating_hours'),
  );
}

/// One saved delivery / meeting address (the "My Addresses" list).
class UserAddress {
  final String id, label, recipient, phone, line, city, region, postcode;
  final bool isDefault;

  UserAddress.fromMap(Map<String, dynamic> m)
    : id = m['id'] as String,
      label = (m['label'] ?? 'Home').toString(),
      recipient = (m['recipient'] ?? '').toString(),
      phone = (m['phone'] ?? '').toString(),
      line = (m['address_line'] ?? '').toString(),
      city = (m['city'] ?? '').toString(),
      region = (m['region'] ?? '').toString(),
      postcode = (m['postcode'] ?? '').toString(),
      isDefault = (m['is_default'] as bool?) ?? false;
}

class Property {
  final String id, title, city, type;
  final String? address, imageUrl;
  final double price;
  final int bedrooms, bathrooms;
  final bool available;
  final double? lat, lng; // map position (columns latitude / longitude)
  final DateTime createdAt;
  // ---- detail page fields (see schema_rental_update.sql) ----
  final String description, furnished;
  final String houseRules; // free-text rules written by the landlord
  final Map<String, int> lifestyle; // structured rules, see lifestyle.dart
  final List<String> amenities, images;
  final String? videoUrl; // optional walkthrough video (column video_url)
  final double? sizeSqm;
  final int? floor;
  final String? landlordId,
      contactName,
      contactPhone,
      contactWhatsapp,
      contactEmail;

  static List<String> _list(dynamic v) =>
      v is List ? v.map((e) => e.toString()).toList() : <String>[];

  /// All photos: the gallery list, or just the cover image.
  List<String> get gallery =>
      images.isNotEmpty ? images : [if (imageUrl != null) imageUrl!];

  Property.fromMap(Map<String, dynamic> m)
    : id = m['id'] as String,
      title = m['title'] as String,
      city = m['city'] as String,
      type = (m['property_type'] ?? 'Apartment') as String,
      address = m['address'] as String?,
      imageUrl = m['image_url'] as String?,
      price = (m['price'] as num).toDouble(),
      bedrooms = (m['bedrooms'] as num?)?.toInt() ?? 1,
      bathrooms = (m['bathrooms'] as num?)?.toInt() ?? 1,
      available = (m['is_available'] as bool?) ?? true,
      lat = (m['latitude'] as num?)?.toDouble(),
      lng = (m['longitude'] as num?)?.toDouble(),
      createdAt = DateTime.parse(m['created_at'] as String),
      description = (m['description'] ?? '').toString(),
      furnished = (m['furnished'] ?? 'Unfurnished').toString(),
      houseRules = (m['house_rules'] ?? '').toString(),
      lifestyle = parseLifestyle(m['lifestyle']),
      amenities = _list(m['amenities']),
      images = _list(m['images']),
      videoUrl =
          (m['video_url'] as String?)?.trim().isEmpty == true
              ? null
              : m['video_url'] as String?,
      sizeSqm = (m['size_sqm'] as num?)?.toDouble(),
      floor = (m['floor'] as num?)?.toInt(),
      landlordId = m['landlord_id'] as String?,
      contactName = m['contact_name'] as String?,
      contactPhone = m['contact_phone'] as String?,
      contactWhatsapp = m['contact_whatsapp'] as String?,
      contactEmail = m['contact_email'] as String?;
}

/// Landlord insight numbers for a period (see landlord_insights() in
/// supabase/insights_and_profiles.sql).
class InsightStats {
  final int clicks, visits;
  const InsightStats(this.clicks, this.visits);
}

/// What a customer may see of a landlord. View only: no private details.
class LandlordPublic {
  final String name, bio, city, region;
  final String businessName, businessPhone, businessEmail;
  final String website, businessAddress, operatingHours;
  final int listings;
  const LandlordPublic({
    this.name = '',
    this.bio = '',
    this.city = '',
    this.region = '',
    this.businessName = '',
    this.businessPhone = '',
    this.businessEmail = '',
    this.website = '',
    this.businessAddress = '',
    this.operatingHours = '',
    this.listings = 0,
  });

  static String _s(Map m, String k) => (m[k] ?? '').toString();

  factory LandlordPublic.fromMap(Map m) => LandlordPublic(
    name: _s(m, 'name'),
    bio: _s(m, 'bio'),
    city: _s(m, 'city'),
    region: _s(m, 'region'),
    businessName: _s(m, 'business_name'),
    businessPhone: _s(m, 'business_phone'),
    businessEmail: _s(m, 'business_email'),
    website: _s(m, 'website'),
    businessAddress: _s(m, 'business_address'),
    operatingHours: _s(m, 'operating_hours'),
    listings: (m['listings'] as num?)?.toInt() ?? 0,
  );
}

class FavItem {
  final Property property;
  final DateTime savedAt;
  const FavItem(this.property, this.savedAt);
}

/// One monthly payment (month 2, 3, ...) of an approved booking. Month 1 is
/// paid when booking. A month opens for payment on its start date.
class Installment {
  final String id;
  final int monthNo;
  final DateTime dueDate;
  final double amount;
  final DateTime? paidAt;

  /// The customer already opened a Stripe payment page for this month.
  final bool hasSession;

  bool get paid => paidAt != null;

  /// The month has started, so the customer can pay it now.
  bool get isOpen {
    final n = DateTime.now();
    return !dueDate.isAfter(DateTime(n.year, n.month, n.day));
  }

  Installment.fromMap(Map<String, dynamic> m)
    : id = m['id'] as String,
      monthNo = (m['month_no'] as num).toInt(),
      dueDate = DateTime.parse(m['due_date'] as String),
      amount = (m['amount'] as num).toDouble(),
      paidAt = DateTime.tryParse((m['paid_at'] ?? '').toString())?.toLocal(),
      hasSession = m['stripe_session_id'] != null;
}

class Booking {
  final String id, reference, title, city, status;
  final String? propertyId;

  /// Apartment / House / Room ... (only loaded on the landlord side, from the
  /// joined property row). Empty when it is not known.
  final String propertyType;
  final DateTime createdAt, startDate;
  final int months;
  final double amount;

  /// 'stripe' | 'offline' | null (not chosen yet)
  final String? paymentMethod;

  /// none | refunded
  final String refundStatus;
  final String cancelReason;

  // Details shown on the booking-details screen (all optional: older rows
  // may not have them).
  final DateTime? endDate, paidAt;
  final String purpose, note, cancelledBy;
  final int? occupants;
  final double? sstAmount;

  /// Set when the customer's card payment went through. The booking stays
  /// 'pending' until the landlord approves it.
  final DateTime? paymentReceivedAt;

  /// Months 2..N (empty for a 1-month stay or before approval).
  final List<Installment> installments;

  bool get paidOnline => paymentReceivedAt != null;

  /// Waiting for the LANDLORD to review: the customer paid online, or chose
  /// "pay the landlord directly". Still 'pending' in the database.
  bool get underReview =>
      status == 'pending' && (paidOnline || paymentMethod == 'offline');

  /// Booked but not paid yet (customer still has to pay or cancel).
  bool get paymentPending => status == 'pending' && !underReview;

  /// Approved, but some of the later months are still unpaid.
  bool get monthlyPending =>
      status == 'paid' && installments.any((i) => !i.paid);

  /// The earliest unpaid month (null when there is none).
  Installment? get nextInstallment {
    final open = installments.where((i) => !i.paid).toList()
      ..sort((a, b) => a.monthNo.compareTo(b.monthNo));
    return open.isEmpty ? null : open.first;
  }

  /// Money that really came in for this booking. A cancelled booking counts
  /// as 0 (it was refunded or never paid), so cancelling takes it out of the
  /// sales total. Month 1 counts once it is paid online or the landlord
  /// approved it; every later month counts once that month is paid.
  double get collected {
    if (status == 'cancelled') return 0;
    final firstPaid = status == 'paid' || paidOnline;
    if (!firstPaid) return 0;
    return amount + installments.where((i) => i.paid).fold(0.0, (t, i) => t + i.amount);
  }

  /// 'pending' | 'review' | 'monthly' | 'paid' | 'cancelled'
  String get stage {
    if (status == 'cancelled') return 'cancelled';
    if (status == 'paid') return monthlyPending ? 'monthly' : 'paid';
    return underReview ? 'review' : 'pending';
  }

  Booking.fromMap(Map<String, dynamic> m)
    : id = m['id'] as String,
      reference = m['reference'] as String,
      title = m['property_title'] as String,
      city = m['property_city'] as String,
      status = m['status'] as String,
      propertyId = m['property_id'] as String?,
      propertyType = (m['properties'] is Map
              ? (m['properties'] as Map)['property_type']
              : null)
          ?.toString() ??
          '',
      createdAt = DateTime.parse(m['created_at'] as String).toLocal(),
      startDate = DateTime.parse(m['start_date'] as String),
      months = (m['months'] as num).toInt(),
      amount = (m['amount'] as num).toDouble(),
      paymentMethod = m['payment_method'] as String?,
      refundStatus = (m['refund_status'] ?? 'none').toString(),
      cancelReason = (m['cancel_reason'] ?? '').toString(),
      endDate = DateTime.tryParse((m['end_date'] ?? '').toString()),
      paidAt = DateTime.tryParse((m['paid_at'] ?? '').toString())?.toLocal(),
      purpose = (m['purpose'] ?? '').toString(),
      note = (m['note'] ?? '').toString(),
      cancelledBy = (m['cancelled_by'] ?? '').toString(),
      occupants = (m['occupants'] as num?)?.toInt(),
      sstAmount = (m['sst_amount'] as num?)?.toDouble(),
      paymentReceivedAt =
          DateTime.tryParse((m['payment_received_at'] ?? '').toString())?.toLocal(),
      installments = [
        for (final i in (m['booking_installments'] as List? ?? const []))
          Installment.fromMap(Map<String, dynamic>.from(i as Map)),
      ];
}

/// Bumped whenever a favourite is added or removed, so other screens can refresh.
final ValueNotifier<int> favVersion = ValueNotifier<int>(0);

String _two(int n) => n.toString().padLeft(2, '0');
String isoDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

// ---------------- Service ----------------
class ProfileService {
  ProfileService._();

  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw const AuthException('Please sign in first');
    return id;
  }

  static Future<T> _run<T>(Future<T> Function() job) async {
    try {
      return await job().timeout(const Duration(seconds: 30));
    } on sb.AuthException catch (e) {
      throw AuthException(e.message);
    } on sb.PostgrestException catch (e) {
      throw AuthException(e.message);
    } on TimeoutException {
      throw const AuthException(
        'The server took too long. Check your connection.',
      );
    }
  }

  // ----- profile -----
  static Future<ProfileData> loadProfile() => _run(() async {
    // select() with no columns keeps working even before the new columns exist.
    final row =
        await _db.from('profiles').select().eq('id', _uid).maybeSingle();
    return ProfileData.fromMap(row);
  });

  /// [fields] uses the database column names (see schema_update.sql).
  static Future<void> saveProfile(Map<String, dynamic> fields) =>
      _run(() async {
        final clean = fields.map(
          (k, v) => MapEntry(k, v is String ? v.trim() : v),
        );
        final rows = await _db
            .from('profiles')
            .update(clean)
            .eq('id', _uid)
            .select('id');
        if (rows.isEmpty) throw const AuthException('Profile not found');
      });

  // ----- addresses -----
  static Future<List<UserAddress>> loadAddresses() => _run(() async {
    final rows = await _db
        .from('addresses')
        .select()
        .eq('user_id', _uid)
        .order('is_default', ascending: false)
        .order('created_at', ascending: false);
    return rows.map((r) => UserAddress.fromMap(r)).toList();
  });

  static Future<void> saveAddress({
    String? id,
    required Map<String, dynamic> fields,
    required bool makeDefault,
  }) => _run(() async {
    String savedId;
    if (id == null) {
      final row =
          await _db
              .from('addresses')
              .insert({'user_id': _uid, ...fields, 'is_default': false})
              .select('id')
              .single();
      savedId = row['id'] as String;
    } else {
      await _db
          .from('addresses')
          .update(fields)
          .eq('id', id)
          .eq('user_id', _uid);
      savedId = id;
    }
    if (makeDefault) await _makeDefault(savedId);
  });

  static Future<void> _makeDefault(String id) async {
    // Clear the old default first: only one default is allowed per user.
    await _db
        .from('addresses')
        .update({'is_default': false})
        .eq('user_id', _uid)
        .neq('id', id);
    await _db
        .from('addresses')
        .update({'is_default': true})
        .eq('id', id)
        .eq('user_id', _uid);
  }

  static Future<void> setDefaultAddress(String id) =>
      _run(() => _makeDefault(id));

  static Future<void> deleteAddress(String id) => _run(() async {
    await _db.from('addresses').delete().eq('id', id).eq('user_id', _uid);
  });

  // ----- password -----
  /// False for accounts that only ever signed in with Google.
  static bool get hasPasswordLogin {
    final ids = _db.auth.currentUser?.identities;
    if (ids == null || ids.isEmpty) return true;
    return ids.any((i) => i.provider == 'email');
  }

  static Future<void> changePassword({String? current, required String next}) =>
      _run(() async {
        final email = _db.auth.currentUser?.email;
        if (current != null && email != null) {
          try {
            await _db.auth.signInWithPassword(email: email, password: current);
          } on sb.AuthException {
            throw const AuthException('WRONG_CURRENT');
          }
        }
        await _db.auth.updateUser(sb.UserAttributes(password: next));
      });

  // ----- deactivate account (temporary; logging in again reactivates) -----
  static Future<void> deactivateAccount() => _run(() async {
    await _db.rpc('deactivate_my_account');
    try {
      await _db.auth.signOut(scope: sb.SignOutScope.local);
    } catch (_) {
      // The account is already deactivated on the server.
    }
  });

  // ----- delete account -----
  static Future<void> deleteAccount() => _run(() async {
    await _db.rpc('delete_my_account');
    try {
      await _db.auth.signOut(scope: sb.SignOutScope.local);
    } catch (_) {
      // The user is already gone on the server; the local session is cleared anyway.
    }
  });

  // ----- properties and favourites -----
  static Future<List<Property>> listProperties() => _run(() async {
    final rows = await _db
        .from('properties')
        .select()
        .eq('is_available', true)
        .eq('is_approved', true)
        .order('created_at', ascending: false);
    return rows.map((r) => Property.fromMap(r)).toList();
  });

  static Future<Set<String>> favoriteIds() => _run(() async {
    final rows = await _db.from('favorites').select('property_id');
    return rows.map((r) => r['property_id'] as String).toSet();
  });

  static Future<List<FavItem>> loadFavorites() => _run(() async {
    final rows = await _db
        .from('favorites')
        .select('created_at, properties(*)')
        .order('created_at', ascending: false);
    final out = <FavItem>[];
    for (final r in rows) {
      final p = r['properties'];
      if (p is Map<String, dynamic>) {
        out.add(
          FavItem(
            Property.fromMap(p),
            DateTime.parse(r['created_at'] as String).toLocal(),
          ),
        );
      }
    }
    return out;
  });

  static Future<void> setFavorite(String propertyId, bool on) => _run(() async {
    if (on) {
      await _db
          .from('favorites')
          .upsert(
            {'user_id': _uid, 'property_id': propertyId},
            onConflict: 'user_id,property_id',
            ignoreDuplicates: true,
          );
    } else {
      await _db
          .from('favorites')
          .delete()
          .eq('user_id', _uid)
          .eq('property_id', propertyId);
    }
    favVersion.value++;
  });

  // ----- bookings (transaction history) -----
  static Future<List<Booking>> loadBookings() => _run(() async {
    Future<List<dynamic>> go(String cols) => _db
        .from('bookings')
        .select(cols)
        .order('created_at', ascending: false)
        .limit(500);
    List<dynamic> rows;
    try {
      rows = await go('*, booking_installments(*)');
    } catch (_) {
      rows = await go('*'); // monthly-payments table not created yet
    }
    return rows.map((r) => Booking.fromMap(Map<String, dynamic>.from(r as Map))).toList();
  });

  /// Landlord side of the same list: bookings made on this landlord's properties.
  /// Needs the book_landlord_read policy from schema_rental_update.sql.
  static Future<List<Booking>> loadSales() => _run(() async {
    Future<List<dynamic>> go(String cols) => _db
        .from('bookings')
        .select(cols)
        .eq('properties.landlord_id', _uid)
        .order('created_at', ascending: false)
        .limit(500);
    List<dynamic> rows;
    try {
      rows = await go(
        '*, properties!inner(landlord_id, property_type), booking_installments(*)',
      );
    } catch (_) {
      rows = await go('*, properties!inner(landlord_id, property_type)');
    }
    return rows.map((r) => Booking.fromMap(Map<String, dynamic>.from(r as Map))).toList();
  });

  // ----- housemate preferences (student) -----
  /// The student's own answers (profiles.lifestyle). Empty before they set
  /// them, or before the SQL file was run.
  static Future<Map<String, int>> loadMyLifestyle() async {
    try {
      final row = await _db
          .from('profiles')
          .select()
          .eq('id', _uid)
          .maybeSingle()
          .timeout(const Duration(seconds: 20));
      return parseLifestyle(row?['lifestyle']);
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveMyLifestyle(Map<String, int> answers) =>
      saveProfile({'lifestyle': answers});

  // ----- insights / landlord profile -----
  /// Counts one click on a listing. Fire and forget: never blocks the page and
  /// never shows an error (the database ignores the landlord's own clicks and
  /// repeat clicks by the same person within 30 minutes).
  static void recordPropertyView(String propertyId) {
    _db.rpc('record_property_view', params: {'pid': propertyId}).then((_) {}).catchError((_) {});
  }

  /// Counts one visit to a landlord's profile page (same rules).
  static void recordProfileVisit(String landlordId) {
    _db.rpc('record_profile_visit', params: {'lid': landlordId}).then((_) {}).catchError((_) {});
  }

  /// Clicks and profile visits for the last [days] days, today included.
  static Future<InsightStats> loadInsights({int days = 7}) => _run(() async {
    final r = await _db.rpc('landlord_insights', params: {'p_days': days});
    final m = (r is List ? (r.isEmpty ? null : r.first) : r) as Map?;
    return InsightStats(
      (m?['clicks'] as num?)?.toInt() ?? 0,
      (m?['visits'] as num?)?.toInt() ?? 0,
    );
  });

  /// Public (view only) details of a landlord. null when the database function
  /// is not installed or the person is not a landlord.
  static Future<LandlordPublic?> loadLandlordPublic(String landlordId) async {
    try {
      final r = await _db
          .rpc('get_landlord_public_profile', params: {'lid': landlordId})
          .timeout(const Duration(seconds: 20));
      final m = (r is List ? (r.isEmpty ? null : r.first) : r);
      return m is Map ? LandlordPublic.fromMap(m) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<Property?> getProperty(String id) => _run(() async {
    final row =
        await _db.from('properties').select().eq('id', id).maybeSingle();
    return row == null ? null : Property.fromMap(row);
  });

  static Future<bool> isFree(String propertyId, DateTime start, int months) =>
      _run(() async {
        final r = await _db.rpc(
          'is_property_free',
          params: {
            'pid': propertyId,
            'start_d': isoDate(start),
            'n_months': months,
          },
        );
        return r == true;
      });

  /// Earliest start date on or after [from] that is free for [months], or null.
  static Future<DateTime?> nextAvailable(
    String propertyId,
    DateTime from,
    int months,
  ) => _run(() async {
    final r = await _db.rpc(
      'next_available_start',
      params: {'pid': propertyId, 'from_d': isoDate(from), 'n_months': months},
    );
    return r == null ? null : DateTime.parse(r.toString());
  });

  static Future<void> createBooking(
    String propertyId,
    DateTime start,
    int months,
  ) => _run(() async {
    await _db.rpc(
      'create_booking',
      params: {
        'pid': propertyId,
        'start_d': isoDate(start),
        'n_months': months,
      },
    );
  });
}
