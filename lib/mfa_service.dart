import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart';
import 'validators.dart';

// =====================================================================
// Two-step verification (MFA) for the signed-in user.
//
//   Phone : Supabase's own SMS factor. The code proves the person owns the
//           number (like the email code proves the email), and the database
//           can require it (session level "aal2").
//   Email : a code sent to the account email after the password. Supabase has
//           no email factor, so the switch is stored in profiles.mfa_email
//           and checked by the app at login.
//
// Needs supabase/fixes_nov2026.sql (set_my_mfa) and, for SMS, a phone provider in Supabase.
// =====================================================================

/// Turns Supabase error codes into something a student can act on.
/// Unknown errors keep Supabase's own message.
String friendlyAuthMessage(sb.AuthException e) {
  final m = e.message.toLowerCase();
  switch (e.code) {
    case 'otp_expired':
    case 'mfa_challenge_expired':
      return 'That code has expired. Tap Resend to get a new one.';
    case 'mfa_verification_failed':
    case 'mfa_verification_rejected':
      return 'That code is not correct. Check it and try again.';
    case 'over_sms_send_rate_limit':
      return 'Too many text messages were requested. Wait a few minutes and try again.';
    case 'over_email_send_rate_limit':
    case 'over_request_rate_limit':
      return 'Too many requests. Please wait a minute and try again.';
    case 'sms_send_failed':
      return 'The text message could not be sent. Check the number and try again.';
    case 'mfa_phone_enroll_not_enabled':
    case 'mfa_phone_verify_not_enabled':
    case 'phone_provider_disabled':
      return 'Phone codes are not switched on for this app yet. '
          'Turn on Phone MFA and an SMS provider in Supabase.';
    case 'insufficient_aal':
      return 'Please confirm with a code first.';
    case 'mfa_factor_name_conflict':
    case 'mfa_factor_not_found':
      return 'Something went wrong with the phone setup. Please try again.';
  }
  if (m.contains('provider is not enabled') || m.contains('provider is disabled')) {
    return 'This sign-in method is not set up yet';
  }
  if (m.contains('invalid') && m.contains('token')) {
    return 'That code is not correct. Check it and try again.';
  }
  if (m.contains('expired')) return 'That code has expired. Tap Resend to get a new one.';
  return e.message;
}

/// What is switched on for the signed-in user.
class MfaStatus {
  final MfaMethod method;

  /// Phone number (E.164) the SMS factor was verified with.
  final String? phone;
  final String? factorId;
  const MfaStatus(this.method, {this.phone, this.factorId});
  bool get on => method != MfaMethod.none;
}

class MfaService {
  static sb.SupabaseClient get _db => sb.Supabase.instance.client;

  static const _missingSql =
      'Two-step verification is not installed in the database yet. '
      'Run supabase/fixes_nov2026.sql in the Supabase SQL editor.';

  static Future<T> _run<T>(Future<T> Function() job) async {
    try {
      return await job().timeout(const Duration(seconds: 30));
    } on sb.AuthException catch (e) {
      throw AuthException(friendlyAuthMessage(e));
    } on sb.PostgrestException catch (e) {
      final m = e.message.toLowerCase();
      if (e.code == '42703' ||
          e.code == '42883' ||
          e.code == 'PGRST202' ||
          e.code == 'PGRST204' ||
          m.contains('set_my_mfa') ||
          m.contains('mfa_email') ||
          m.contains('verified_phone')) {
        throw const AuthException(_missingSql);
      }
      throw AuthException(e.message);
    } on TimeoutException {
      throw const AuthException(
        'The server took too long. Check your connection and try again.',
      );
    }
  }

  static sb.User get _user {
    final u = _db.auth.currentUser;
    if (u == null) throw const AuthException('Please log in again.');
    return u;
  }

  /// Email of the signed-in account (empty if nobody is signed in).
  static String get accountEmail => _db.auth.currentUser?.email ?? '';

  // ---------------- status ----------------

  static Future<MfaStatus> status() async {
    final u = _db.auth.currentUser;
    if (u == null) return const MfaStatus(MfaMethod.none);
    var emailOn = false;
    String? verifiedPhone;
    try {
      final row = await _db
          .from('profiles')
          .select('mfa_email, verified_phone')
          .eq('id', u.id)
          .maybeSingle();
      emailOn = row?['mfa_email'] == true;
      final p = (row?['verified_phone'] ?? '').toString();
      verifiedPhone = p.isEmpty ? null : p;
    } catch (_) {
      // Columns not installed yet: everything shows as off.
    }
    try {
      final f = (await _db.auth.mfa.listFactors()).phone;
      if (f.isNotEmpty) {
        return MfaStatus(MfaMethod.phone, phone: verifiedPhone, factorId: f.first.id);
      }
    } catch (_) {}
    return MfaStatus(emailOn ? MfaMethod.email : MfaMethod.none, phone: verifiedPhone);
  }

  /// The number this account has verified, whatever method is on (for the
  /// "Verified" badge on the profile).
  static Future<String?> verifiedPhone() async {
    final u = _db.auth.currentUser;
    if (u == null) return null;
    try {
      final row = await _db
          .from('profiles')
          .select('verified_phone')
          .eq('id', u.id)
          .maybeSingle();
      final p = (row?['verified_phone'] ?? '').toString();
      return p.isEmpty ? null : p;
    } catch (_) {
      return null;
    }
  }

  // ---------------- email code ----------------

  static Future<MfaChallenge> _sendEmail() async {
    final email = _user.email ?? '';
    if (email.isEmpty) throw const AuthException('This account has no email address.');
    await _db.auth.signInWithOtp(email: email, shouldCreateUser: false);
    return MfaChallenge(method: MfaMethod.email, email: email, destination: maskEmail(email));
  }

  static Future<MfaChallenge> startEmail() => _run(_sendEmail);

  static Future<void> _verifyEmail(String email, String code) async {
    await _db.auth.verifyOTP(type: sb.OtpType.email, email: email, token: code.trim());
  }

  /// Writes go through set_my_mfa() (supabase/fixes_nov2026.sql): the profiles
  /// table does not let the app update these columns directly, which caused
  /// "permission denied for table profiles".
  static Future<void> _setEmailFlag(bool on) async {
    await _db.rpc('set_my_mfa', params: {'p_mfa_email': on});
  }

  static Future<void> confirmEmail(MfaChallenge c, String code) => _run(() async {
    await _verifyEmail(c.email, code); // proves the person can read this inbox
    await _setEmailFlag(true);
  });

  // ---------------- phone code ----------------

  static Future<MfaChallenge> startPhone(String e164) => _run(() async {
    if (!isE164(e164)) throw const AuthException('Enter a valid phone number.');
    final u = _user;
    // A half-finished earlier attempt would block a new one: remove it.
    final existing = await _db.auth.mfa.listFactors();
    if (existing.phone.isNotEmpty) {
      throw const AuthException(
        'A phone is already set up. Turn off phone codes first, then verify the new number.',
      );
    }
    for (final f in _db.auth.currentUser?.factors ?? <sb.Factor>[]) {
      if (f.factorType == sb.FactorType.phone && f.status == sb.FactorStatus.unverified) {
        try {
          await _db.auth.mfa.unenroll(f.id);
        } catch (_) {}
      }
    }
    final en = await _db.auth.mfa.enroll(
      factorType: sb.FactorType.phone,
      phone: e164,
      friendlyName: 'phone-${DateTime.now().millisecondsSinceEpoch}',
    );
    final ch = await _db.auth.mfa.challenge(factorId: en.id);
    return MfaChallenge(
      method: MfaMethod.phone,
      email: u.email ?? '',
      destination: maskPhone(e164),
      factorId: en.id,
      challengeId: ch.id,
    );
  });

  static Future<void> confirmPhone(MfaChallenge c, String code, String e164) => _run(() async {
    await _db.auth.mfa.verify(
      factorId: c.factorId!,
      challengeId: c.challengeId!,
      code: code.trim(),
    );
    // Remember which number was verified (shown as "Verified" on the profile).
    // Phone replaces email codes, so the email switch is turned off.
    await _db.rpc(
      'set_my_mfa',
      params: {
        'p_mfa_email': false,
        'p_verified_phone': e164,
        'p_change_phone': true,
      },
    );
  });

  // ---------------- resend / turn off ----------------

  /// Sends a new code for [c]. Phone codes get a new challenge id.
  static Future<MfaChallenge> resend(MfaChallenge c) => _run(() async {
    if (c.method == MfaMethod.phone) {
      final ch = await _db.auth.mfa.challenge(factorId: c.factorId!);
      return c.withChallenge(ch.id);
    }
    return _sendEmail();
  });

  /// Turning it off needs a fresh code, so a borrowed phone cannot disable it.
  static Future<MfaChallenge> startDisable(MfaStatus s) => _run(() async {
    if (s.method == MfaMethod.phone && s.factorId != null) {
      final ch = await _db.auth.mfa.challenge(factorId: s.factorId!);
      return MfaChallenge(
        method: MfaMethod.phone,
        email: _user.email ?? '',
        destination: s.phone == null ? 'your phone' : maskPhone(s.phone!),
        factorId: s.factorId,
        challengeId: ch.id,
      );
    }
    return _sendEmail();
  });

  static Future<void> confirmDisable(MfaStatus s, MfaChallenge c, String code) => _run(() async {
    if (c.method == MfaMethod.phone) {
      // Verifying first lifts the session to the level Supabase needs to
      // remove a verified factor.
      await _db.auth.mfa.verify(
        factorId: c.factorId!,
        challengeId: c.challengeId!,
        code: code.trim(),
      );
      await _db.auth.mfa.unenroll(c.factorId!);
      await _db.rpc(
        'set_my_mfa',
        params: {'p_verified_phone': null, 'p_change_phone': true},
      );
    } else {
      await _verifyEmail(c.email, code);
      await _setEmailFlag(false);
    }
  });
}
