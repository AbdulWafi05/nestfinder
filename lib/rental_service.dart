import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:url_launcher/url_launcher.dart';

import 'auth_service.dart' show AuthException;
import 'payment_service.dart' show PaymentService, PayMethodInfo;
import 'profile_service.dart' show isoDate;

/// Strips the time so two dates on the same day compare equal.
DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// A period that is already taken (paid, or held while someone pays).
class BusyRange {
  final DateTime start, end;
  const BusyRange(this.start, this.end);
  bool covers(DateTime d) => !d.isBefore(start) && !d.isAfter(end);
}

double _r2(double v) => (v * 100).round() / 100;

/// Same rule as create_rental() in the database: months = ceil(days / 30).
/// The database recalculates every amount itself, this is only for display.
///
/// Rent now charges ONLY THE FIRST MONTH ([payNow]). [total] is an estimate of
/// the whole stay: the real amount can change with utilities (electricity,
/// water ...) or other charges agreed with the landlord.
class Quote {
  final int days, months;
  final double monthly;

  /// Service tax rate as a fraction (0.06 = 6%). 0 = exempt (residential rent).
  final double sstRate;
  const Quote(this.days, this.months, this.monthly, [this.sstRate = 0]);

  static const minDays = 30;

  factory Quote.of(
    double monthlyPrice,
    DateTime start,
    DateTime end, {
    double sstRate = 0,
  }) {
    final days = dayOnly(end).difference(dayOnly(start)).inDays + 1;
    final months = (days / 30).ceil().clamp(1, 1000);
    return Quote(days, months, monthlyPrice, sstRate);
  }

  /// First month: what the customer pays now.
  double get firstMonthRent => monthly;
  double get firstMonthSst => _r2(monthly * sstRate);
  double get payNow => firstMonthRent + firstMonthSst;

  /// Whole stay (estimate).
  double get rentTotal => monthly * months;
  double get sstTotal => _r2(rentTotal * sstRate);
  double get total => rentTotal + sstTotal;
  double get remaining => total - payNow;
}

class RentalHold {
  final String bookingId, reference;
  final double amount; // charged now (first month + SST)
  final double totalEstimate, sst;
  const RentalHold(
    this.bookingId,
    this.reference,
    this.amount, {
    double? totalEstimate,
    this.sst = 0,
  }) : totalEstimate = totalEstimate ?? amount;
}

class RentalService {
  RentalService._();
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static Future<T> _run<T>(Future<T> Function() job) async {
    try {
      return await job().timeout(const Duration(seconds: 30));
    } on sb.AuthException catch (e) {
      throw AuthException(e.message);
    } on sb.PostgrestException catch (e) {
      throw AuthException(e.message);
    } on sb.FunctionException catch (e) {
      final d = e.details;
      throw AuthException(
        d is Map && d['error'] != null
            ? '${d['error']}'
            : 'Payment service error',
      );
    } on TimeoutException {
      throw const AuthException(
        'The server took too long. Check your connection.',
      );
    }
  }

  // ---------------- availability ----------------
  static Future<List<BusyRange>> busyRanges(String pid) => _run(() async {
    final rows = await _db.rpc('property_busy_ranges', params: {'pid': pid});
    return (rows as List)
        .map(
          (r) => BusyRange(
            DateTime.parse(r['start_date'].toString()),
            DateTime.parse(r['end_date'].toString()),
          ),
        )
        .toList();
  });

  static Future<bool> isFree(String pid, DateTime s, DateTime e) =>
      _run(() async {
        final r = await _db.rpc(
          'is_property_free_range',
          params: {'pid': pid, 'start_d': isoDate(s), 'end_d': isoDate(e)},
        );
        return r == true;
      });

  // ---------------- rent now ----------------
  /// Creates a pending booking that holds the dates for 30 minutes.
  static Future<RentalHold> createRental({
    required String propertyId,
    required DateTime start,
    required DateTime end,
    required String purpose,
    required int occupants,
    required String note,
  }) => _run(() async {
    final r = await _db.rpc(
      'create_rental',
      params: {
        'pid': propertyId,
        'start_d': isoDate(start),
        'end_d': isoDate(end),
        'p_purpose': purpose,
        'p_occupants': occupants,
        'p_note': note.trim(),
      },
    );
    final row = (r is List ? r.first : r) as Map<String, dynamic>;
    return RentalHold(
      row['booking_id'] as String,
      row['reference'] as String,
      (row['amount'] as num).toDouble(),
      totalEstimate: (row['total_amount'] as num?)?.toDouble(),
      sst: (row['sst_amount'] as num?)?.toDouble() ?? 0,
    );
  });

  /// Service tax rate set in the database (app_settings 'sst_rate'), e.g. 0.06.
  /// 0 when exempt or when the setting is not installed yet.
  static Future<double> sstRate() async {
    try {
      final r = await _db
          .rpc('get_sst_rate')
          .timeout(const Duration(seconds: 15));
      return (r as num?)?.toDouble() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Customer cancels a booking the landlord has not approved yet. [reason] is
  /// sent to the landlord. If the customer already paid ONLINE ([paidOnline])
  /// the server also refunds the card payment; otherwise a database function
  /// (supabase/fixes_nov2026.sql) just cancels it.
  static Future<void> cancelRental(
    String bookingId, {
    String reason = '',
    bool paidOnline = false,
  }) => _run(() async {
    if (paidOnline) {
      final res = await _db.functions.invoke(
        'booking-manage',
        body: {'booking_id': bookingId, 'reason': reason.trim()},
      );
      final d = res.data;
      if (d is Map && d['error'] != null) throw AuthException('${d['error']}');
      return;
    }
    if (reason.trim().isEmpty) {
      await _db.rpc('cancel_rental', params: {'bid': bookingId});
      return;
    }
    await _db.rpc(
      'cancel_rental',
      params: {'bid': bookingId, 'p_reason': reason.trim()},
    );
  });

  /// Name / email / phone of the customer who made a booking (landlord only).
  /// null when the database function is not installed or nothing is shared.
  static Future<Map<String, dynamic>?> bookingCustomer(String bookingId) async {
    try {
      final r = await _db
          .rpc('landlord_booking_customer', params: {'bid': bookingId})
          .timeout(const Duration(seconds: 20));
      return r is Map ? Map<String, dynamic>.from(r) : null;
    } catch (_) {
      return null;
    }
  }

  /// 'stripe' (pay online now) or 'offline' (pay the landlord directly; the
  /// landlord confirms with "Mark as paid").
  static Future<void> setPaymentMethod(String bookingId, String method) =>
      _run(
        () async => _db.rpc(
          'set_booking_payment_method',
          params: {'bid': bookingId, 'p_method': method},
        ),
      );

  // ---------------- landlord actions on a booking ----------------
  /// The landlord approves a booking that was paid online or "pay directly":
  /// pending -> paid. The customer is notified, and the monthly payments for
  /// the later months are created. Needs landlord_approve_booking()
  /// (supabase/fixes_nov2026.sql); an older database falls back to the old function.
  static Future<void> landlordMarkPaid(String bookingId) => _run(() async {
    try {
      await _db.rpc('landlord_approve_booking', params: {'bid': bookingId});
    } on sb.PostgrestException catch (e) {
      final missing = e.code == 'PGRST202' || e.code == '42883';
      if (!missing) rethrow;
      await _db.rpc('landlord_mark_paid', params: {'bid': bookingId});
    }
  });

  /// Cancels a booking. Unpaid: simple cancel. Paid online: the server also
  /// refunds the customer on Stripe (and the booking stays PAID if that fails).
  /// Returns what happened to the money: none | refunded | offline.
  static Future<String> landlordCancel(
    String bookingId, {
    required bool paid,
    String reason = '',
  }) => _run(() async {
    if (!paid) {
      await _db.rpc(
        'landlord_cancel_unpaid',
        params: {'bid': bookingId, 'p_reason': reason},
      );
      return 'none';
    }
    final res = await _db.functions.invoke(
      'booking-manage',
      body: {'booking_id': bookingId, 'reason': reason},
    );
    final d = res.data;
    if (d is Map && d['error'] != null) throw AuthException('${d['error']}');
    return d is Map ? '${d['refund'] ?? 'none'}' : 'none';
  });

  /// 'pending' | 'received' (paid online, waiting for the landlord) | 'paid' | 'cancelled'
  static Future<String> bookingStatus(String bookingId) => _run(() async {
    final row =
        await _db
            .from('bookings')
            .select()
            .eq('id', bookingId)
            .maybeSingle();
    final st = (row?['status'] ?? 'pending').toString();
    if (st == 'pending' && row?['payment_received_at'] != null) return 'received';
    return st;
  });

  /// A monthly payment: 'paid' once Stripe confirmed it, otherwise 'pending'.
  static Future<String> installmentStatus(String installmentId) => _run(() async {
    final row =
        await _db
            .from('booking_installments')
            .select('paid_at')
            .eq('id', installmentId)
            .maybeSingle();
    return row?['paid_at'] != null ? 'paid' : 'pending';
  });

  // ---------------- Stripe ----------------
  /// Asks the server (Edge Function) for a Stripe Checkout page.
  /// The server reads the price from the database; the app never sends an amount.
  static Future<Uri> checkoutUrl(String bookingId, {String? installmentId}) =>
      _run(() async {
    // The customer's preferred way to pay (Settings -> Payment methods).
    // The server only uses it to pick which Stripe methods to show first.
    String? method, bank, card;
    try {
      final p = await PaymentService.loadPrefs();
      method = p.method.stripeType;
      bank = p.fpxBank;
      card = p.defaultCardId;
    } catch (_) {
      // No preference saved (or not installed yet): Stripe shows its defaults.
    }
    final res = await _db.functions.invoke(
      'create-checkout',
      body: {
        'booking_id': bookingId,
        if (installmentId != null) 'installment_id': installmentId,
        if (method != null) 'payment_method': method,
        if (bank != null) 'fpx_bank': bank,
        if (card != null) 'default_card_id': card,
        // Web: come back to this site (paid.html is in web/). Must be listed in
        // the ALLOWED_RETURN_ORIGINS secret of create-checkout.
        if (kIsWeb) 'return_origin': Uri.base.origin,
      },
    );
    final data = res.data;
    final url = data is Map ? data['url'] : null;
    if (url is! String) {
      throw AuthException(
        data is Map && data['error'] != null
            ? '${data['error']}'
            : 'Could not start the payment',
      );
    }
    return Uri.parse(url);
  });

  static Future<bool> openCheckout(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);

  /// Asks the server to check with Stripe whether this payment went through and
  /// records it if so. Works even when the Stripe webhook is not set up.
  /// Silent on errors: the normal status check still runs afterwards.
  static Future<void> verifyPayment(String bookingId, {String? installmentId}) async {
    try {
      await _db.functions
          .invoke(
            'verify-payment',
            body: {
              'booking_id': bookingId,
              if (installmentId != null) 'installment_id': installmentId,
            },
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {}
  }

  /// Polls until the payment is recorded (or the booking was cancelled / time
  /// ran out). First payment ends with 'received' (waiting for the landlord) or
  /// 'paid'; a monthly payment ends with 'paid'. Returns the last status seen.
  static Future<String> waitForPayment(
    String bookingId, {
    String? installmentId,
    Duration every = const Duration(seconds: 3),
    Duration timeout = const Duration(minutes: 30),
    bool Function()? cancelled,
  }) async {
    final end = DateTime.now().add(timeout);
    var status = 'pending';
    var round = 0;
    while (DateTime.now().isBefore(end)) {
      if (cancelled?.call() == true) return status;
      // Every few rounds also ask Stripe directly (webhook-independent).
      if (round > 0 && round % 3 == 0) {
        await verifyPayment(bookingId, installmentId: installmentId);
      }
      round++;
      try {
        status = installmentId != null
            ? await installmentStatus(installmentId)
            : await bookingStatus(bookingId);
      } on AuthException {
        // transient network error: keep polling
      }
      if (status == 'paid' || status == 'received' || status == 'cancelled') {
        return status;
      }
      await Future<void>.delayed(every);
    }
    return status;
  }

  // (The old "Request Info" form was removed: customers use the chat.)
}
