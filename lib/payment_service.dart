import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_stripe/flutter_stripe.dart'
    show FailureCode, SetupPaymentSheetParameters, Stripe, StripeException;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:url_launcher/url_launcher.dart';

import 'auth_service.dart' show AuthException;
import 'config.dart';

/// How the customer prefers to pay. Stripe supports the first three in Malaysia.
/// Touch 'n Go is NOT a Stripe method; it is only offered when [kTngEnabled].
enum PayMethod { card, fpx, grabpay, tng }

extension PayMethodInfo on PayMethod {
  String get code => name;

  /// The value Stripe Checkout expects in payment_method_types.
  String get stripeType => switch (this) {
    PayMethod.card => 'card',
    PayMethod.fpx => 'fpx',
    PayMethod.grabpay => 'grabpay',
    PayMethod.tng => 'card', // never sent while TNG is off; safe fallback
  };

  static PayMethod parse(String? s) {
    final m = PayMethod.values.where((e) => e.name == s).firstOrNull;
    if (m == null) return PayMethod.card;
    if (m == PayMethod.tng && !kTngEnabled) return PayMethod.card;
    return m;
  }
}

/// FPX online-banking banks (Stripe's bank codes).
const Map<String, String> kFpxBanks = {
  'maybank2u': 'Maybank2u',
  'cimb': 'CIMB Clicks',
  'public_bank': 'Public Bank',
  'rhb': 'RHB Bank',
  'hong_leong_bank': 'Hong Leong Bank',
  'ambank': 'AmBank',
  'bank_islam': 'Bank Islam',
  'bank_rakyat': 'Bank Rakyat',
  'bsn': 'BSN',
  'affin_bank': 'Affin Bank',
  'alliance_bank': 'Alliance Bank',
  'agrobank': 'Agrobank',
  'bank_muamalat': 'Bank Muamalat',
  'kfh': 'Kuwait Finance House',
  'ocbc': 'OCBC Bank',
  'standard_chartered': 'Standard Chartered',
  'uob': 'UOB',
  'hsbc': 'HSBC',
};

class SavedCard {
  final String id, brand, last4;
  final int expMonth, expYear;

  SavedCard.fromMap(Map<String, dynamic> m)
    : id = m['id'].toString(),
      brand = (m['brand'] ?? 'card').toString(),
      last4 = (m['last4'] ?? '????').toString(),
      expMonth = (m['exp_month'] as num?)?.toInt() ?? 0,
      expYear = (m['exp_year'] as num?)?.toInt() ?? 0;

  String get brandLabel => brand.isEmpty
      ? 'Card'
      : '${brand[0].toUpperCase()}${brand.substring(1)}';
  String get expiry =>
      '${expMonth.toString().padLeft(2, '0')}/${(expYear % 100).toString().padLeft(2, '0')}';
  bool get expired {
    final now = DateTime.now();
    return expYear < now.year || (expYear == now.year && expMonth < now.month);
  }
}

class PaymentPrefs {
  final PayMethod method;
  final String? fpxBank, defaultCardId;
  const PaymentPrefs({
    this.method = PayMethod.card,
    this.fpxBank,
    this.defaultCardId,
  });

  factory PaymentPrefs.fromMap(Map<String, dynamic>? m) => PaymentPrefs(
    method: PayMethodInfo.parse(m?['preferred_method'] as String?),
    fpxBank: m?['fpx_bank'] as String?,
    defaultCardId: m?['default_card_id'] as String?,
  );

  PaymentPrefs copyWith({
    PayMethod? method,
    String? fpxBank,
    bool clearBank = false,
    String? defaultCardId,
    bool clearDefault = false,
  }) => PaymentPrefs(
    method: method ?? this.method,
    fpxBank: clearBank ? null : (fpxBank ?? this.fpxBank),
    defaultCardId: clearDefault ? null : (defaultCardId ?? this.defaultCardId),
  );
}

class PaymentService {
  PaymentService._();
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static String get _uid {
    final id = _db.auth.currentUser?.id;
    if (id == null) throw const AuthException('Please sign in first');
    return id;
  }

  static Future<T> _run<T>(Future<T> Function() job, {int secs = 30}) async {
    try {
      return await job().timeout(Duration(seconds: secs));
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

  static Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    final res = await _db.functions.invoke('payment-methods', body: body);
    final d = res.data;
    if (d is! Map) throw const AuthException('Payment service error');
    if (d['error'] != null) throw AuthException('${d['error']}');
    return Map<String, dynamic>.from(d);
  }

  // ----- saved cards (kept by Stripe) -----
  static Future<List<SavedCard>> cards() => _run(() async {
    final d = await _call({'action': 'list'});
    final list = d['cards'];
    return list is List
        ? list
              .map((e) => SavedCard.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList()
        : <SavedCard>[];
  });

  /// Returns true when the card was saved (phone) or the Stripe page was
  /// opened (web, where the caller should refresh when the user comes back).
  static Future<bool> addCard() async {
    if (kIsWeb) {
      return _run(() async {
        final d = await _call({
          'action': 'setup_checkout',
          'return_url': Uri.base.origin,
        });
        final url = d['url'];
        if (url is! String) throw const AuthException('Could not open Stripe');
        return launchUrl(Uri.parse(url), webOnlyWindowName: '_self');
      });
    }
    if (!stripePublishableKey.startsWith('pk_')) {
      throw const AuthException(
        'Stripe is not set up yet (add your publishable key in config.dart).',
      );
    }
    final d = await _run(() => _call({'action': 'setup_sheet'}));
    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          merchantDisplayName: 'NestFinder',
          customerId: d['customer'] as String,
          customerEphemeralKeySecret: d['ephemeralKey'] as String,
          setupIntentClientSecret: d['setupIntent'] as String,
        ),
      );
      await Stripe.instance.presentPaymentSheet();
      return true;
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) return false; // user closed it
      throw AuthException(e.error.localizedMessage ?? 'Could not save the card');
    }
  }

  static Future<void> removeCard(String id) => _run(() async {
    await _call({'action': 'detach', 'id': id});
  });

  // ----- preferences (no card data, only the choice) -----
  static Future<PaymentPrefs> loadPrefs() => _run(() async {
    final row = await _db
        .from('payment_preferences')
        .select()
        .eq('user_id', _uid)
        .maybeSingle();
    return PaymentPrefs.fromMap(row);
  });

  static Future<void> savePrefs(PaymentPrefs p) => _run(() async {
    await _db.from('payment_preferences').upsert({
      'user_id': _uid,
      'preferred_method': p.method.code,
      'fpx_bank': p.fpxBank,
      'default_card_id': p.defaultCardId,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  });
}
