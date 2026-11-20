import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'auth_service.dart';
import 'mfa_service.dart' show friendlyAuthMessage;
import 'validators.dart' show maskEmail, maskPhone;

/// Supabase backend. Roles live in the `profiles` table, and the database
/// decides the role, so the app can never grant itself 'landlord' or 'admin'.
class SupabaseAuthService implements AuthService {
  // Mobile only. Must match the intent-filter in AndroidManifest.xml and the
  // Redirect URLs in Supabase.
  static const redirect = 'io.supabase.nestfinder://login-callback';

  sb.SupabaseClient get _db => sb.Supabase.instance.client;

  Future<T> _guard<T>(
    Future<T> Function() job, {
    Duration limit = const Duration(seconds: 30),
  }) async {
    try {
      return await job().timeout(limit);
    } on sb.AuthException catch (e) {
      throw AuthException(friendlyAuthMessage(e));
    } on sb.PostgrestException catch (e) {
      throw AuthException(e.message);
    } on TimeoutException {
      throw const AuthException(
        'The server took too long. Check your connection or the email (SMTP) settings.',
      );
    }
  }

  /// A deactivated account stays out until it is reactivated (email code, or
  /// an admin approves a report). Ignored if the columns are not installed yet.
  Future<void> _assertNotDeactivated(sb.User u) async {
    Map<String, dynamic>? r;
    try {
      r =
          await _db
              .from('profiles')
              .select('deactivated_at, deactivated_by')
              .eq('id', u.id)
              .maybeSingle();
    } catch (_) {
      return; // schema_v2_accounts_bookings.sql not run yet
    }
    if (r?['deactivated_at'] != null) {
      await _quietSignOut();
      throw AuthException('$kDeactivated|${r?['deactivated_by'] ?? 'user'}');
    }
  }

  Future<AppUser> _profile(sb.User u) async {
    // An approved landlord applicant who registers later becomes a landlord here.
    try {
      await _db.rpc('sync_landlord_role');
    } catch (_) {}
    await _assertNotDeactivated(u);
    Map<String, dynamic>? row;
    try {
      row =
          await _db
              .from('profiles')
              .select('username, role, is_banned, ban_reason')
              .eq('id', u.id)
              .maybeSingle();
    } on sb.PostgrestException {
      // The ban columns are not in the database yet (admin_setup.sql not run).
      row =
          await _db
              .from('profiles')
              .select('username, role')
              .eq('id', u.id)
              .maybeSingle();
    }
    if (row?['is_banned'] == true) {
      await _quietSignOut();
      throw AuthException('$kBanned|${row?['ban_reason'] ?? ''}');
    }
    final meta = u.userMetadata ?? {};
    final name =
        (row?['username'] ??
                meta['username'] ??
                meta['full_name'] ??
                meta['name'] ??
                u.email?.split('@').first ??
                'user')
            .toString();
    final role = Role.values.firstWhere(
      (r) => r.name == row?['role'],
      orElse: () => Role.customer,
    );
    return AppUser(name, u.email ?? '', role);
  }

  // ---------------- two-step verification ----------------

  Future<Map<String, dynamic>?> _securityRow(String uid) async {
    try {
      return await _db
          .from('profiles')
          .select('is_banned, ban_reason, mfa_email, verified_phone')
          .eq('id', uid)
          .maybeSingle();
    } on sb.PostgrestException {
      // mfa_setup.sql (or admin_setup.sql) is not run yet: no second step.
      try {
        return await _db
            .from('profiles')
            .select('is_banned, ban_reason')
            .eq('id', uid)
            .maybeSingle();
      } on sb.PostgrestException {
        return null;
      }
    }
  }

  /// After the password (or Google) was accepted: does this person still need
  /// to type a code? If so the code is sent now and a challenge is returned.
  Future<MfaChallenge?> _secondStep(sb.User u) async {
    await _assertNotDeactivated(u); // no code is sent to a deactivated account
    final row = await _securityRow(u.id);
    // A banned account never gets a code sent.
    if (row?['is_banned'] == true) {
      await _quietSignOut();
      throw AuthException('$kBanned|${row?['ban_reason'] ?? ''}');
    }
    final email = u.email ?? '';

    // Phone: Supabase's own factor. The session exists but is not "aal2" yet.
    final aal = _db.auth.mfa.getAuthenticatorAssuranceLevel();
    if (aal.nextLevel == sb.AuthenticatorAssuranceLevels.aal2 &&
        aal.currentLevel != sb.AuthenticatorAssuranceLevels.aal2) {
      final factors = (await _db.auth.mfa.listFactors()).phone;
      if (factors.isNotEmpty) {
        final ch = await _db.auth.mfa.challenge(factorId: factors.first.id);
        final p = (row?['verified_phone'] ?? '').toString();
        return MfaChallenge(
          method: MfaMethod.phone,
          email: email,
          destination: p.isEmpty ? 'your phone' : maskPhone(p),
          factorId: factors.first.id,
          challengeId: ch.id,
        );
      }
    }

    // Email: drop the session, then send the code. A session only exists
    // again once the code is verified, so closing the screen leaves the
    // person logged out.
    if (row?['mfa_email'] == true && email.isNotEmpty) {
      await _db.auth.signOut(scope: sb.SignOutScope.local);
      await _db.auth.signInWithOtp(email: email, shouldCreateUser: false);
      return MfaChallenge(
        method: MfaMethod.email,
        email: email,
        destination: maskEmail(email),
      );
    }
    return null;
  }

  @override
  Future<AppUser> verifyMfa(MfaChallenge c, String code) => _guard(() async {
    sb.User? user;
    if (c.method == MfaMethod.phone) {
      await _db.auth.mfa.verify(
        factorId: c.factorId!,
        challengeId: c.challengeId!,
        code: code.trim(),
      );
      user = _db.auth.currentUser;
    } else {
      final res = await _db.auth.verifyOTP(
        type: sb.OtpType.email,
        email: c.email,
        token: code.trim(),
      );
      user = res.user ?? _db.auth.currentUser;
    }
    if (user == null) {
      throw const AuthException('Verification failed, please try again');
    }
    return _profile(user);
  });

  @override
  Future<MfaChallenge> resendMfa(MfaChallenge c) => _guard(() async {
    if (c.method == MfaMethod.phone) {
      final ch = await _db.auth.mfa.challenge(factorId: c.factorId!);
      return c.withChallenge(ch.id);
    }
    await _db.auth.signInWithOtp(email: c.email, shouldCreateUser: false);
    return c;
  });

  @override
  Future<void> signUp({
    required String username,
    required String email,
    required String password,
  }) => _guard(() async {
    final res = await _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'username': username.trim(), 'role': 'customer'},
    );
    // For an email that already has a confirmed account Supabase does not
    // error (to hide which emails exist): it returns a user with no identities.
    if (res.user != null && (res.user!.identities?.isEmpty ?? false)) {
      throw const AuthException(kEmailExists);
    }
  });

  @override
  Future<EmailStatus> emailStatus(String email) async {
    try {
      final r = await _db
          .rpc('auth_email_status', params: {'p_email': email.trim()})
          .timeout(const Duration(seconds: 15));
      return switch (r?.toString()) {
        'email' => EmailStatus.email,
        'google' => EmailStatus.google,
        'both' => EmailStatus.both,
        _ => EmailStatus.none, // none / unverified (may sign up again)
      };
    } catch (_) {
      // Function not installed yet or offline: signUp() still blocks duplicates.
      return EmailStatus.none;
    }
  }

  @override
  Future<AppUser> verifyCode(String email, String code) => _guard(() async {
    final res = await _db.auth.verifyOTP(
      type: sb.OtpType.signup,
      email: email.trim(),
      token: code.trim(),
    );
    final u = res.user ?? _db.auth.currentUser;
    if (u == null) {
      throw const AuthException('Verification failed, please try again');
    }
    return _profile(u);
  });

  @override
  Future<void> resendCode(String email) => _guard(
    () => _db.auth.resend(type: sb.OtpType.signup, email: email.trim()),
  );

  @override
  Future<AppUser> signIn(String email, String password) => _guard(() async {
    final res = await _db.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final step = await _secondStep(res.user!);
    if (step != null) throw MfaRequiredException(step);
    return _profile(res.user!);
  });

  @override
  Future<AppUser> signInWithGoogle({bool register = false}) =>
      _oauth(sb.OAuthProvider.google, register: register);

  // ---- "login must not create accounts" / "register must not reuse one" ----
  // Supabase creates the user the moment Google answers, so we judge it right
  // after: a user created seconds ago is NEW, anything older already existed.
  bool _isNewUser(sb.User u) {
    final created = DateTime.tryParse(u.createdAt);
    final last = DateTime.tryParse(u.lastSignInAt ?? '');
    if (created == null || last == null) return false;
    return last.difference(created).inSeconds.abs() < 15;
  }

  Future<void> _quietSignOut() async {
    try {
      await _db.auth.signOut();
    } catch (_) {}
  }

  Future<void> _enforceGoogleIntent(sb.User u, {required bool register}) async {
    final isNew = _isNewUser(u);
    if (!register && isNew) {
      // Login with a Google email that never registered: remove the account
      // Supabase just auto-created, then refuse.
      try {
        await _db.rpc('delete_my_account');
      } catch (_) {}
      await _quietSignOut();
      throw const AuthException(kNoAccount);
    }
    if (register && !isNew) {
      // Register with an email that already has an account: do not reuse it.
      await _quietSignOut();
      throw const AuthException(kAccountExists);
    }
  }

  // Web only: the page leaves for Google and reloads, so remember the intent.
  static const _intentKey = 'oauth_intent';

  Future<void> _saveIntent(bool register) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _intentKey,
        '${register ? 'register' : 'login'}|${DateTime.now().millisecondsSinceEpoch}',
      );
    } catch (_) {}
  }

  /// Returns 'login' / 'register' if a Google redirect finished in the last
  /// few minutes, else null. Always clears the saved value.
  Future<String?> _takeIntent() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_intentKey);
      if (raw == null) return null;
      await p.remove(_intentKey);
      final parts = raw.split('|');
      final at = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
      final fresh = DateTime.now().millisecondsSinceEpoch - at < 3 * 60 * 1000;
      return fresh ? parts.first : null;
    } catch (_) {
      return null;
    }
  }

  Future<AppUser> _oauth(
    sb.OAuthProvider provider, {
    required bool register,
  }) => _guard(() async {
    // ---------- WEB ----------
    // The whole page goes to the provider and comes back, so the app reloads.
    // StartGate then calls currentUser() and opens the right home screen.
    if (kIsWeb) {
      await _saveIntent(register);
      await _db.auth.signInWithOAuth(
        provider,
        redirectTo: Uri.base.origin,
        // Sign up: always list the Google accounts so the user picks one.
        queryParams: {'prompt': 'select_account'},
      );
      // The page is navigating away; never finish this future.
      return Completer<AppUser>().future;
    }

    // ---------- ANDROID / iOS ----------
    final done = Completer<sb.Session>();
    final sub = _db.auth.onAuthStateChange.listen((s) {
      if (s.event == sb.AuthChangeEvent.signedIn &&
          s.session != null &&
          !done.isCompleted) {
        done.complete(s.session!);
      }
    });
    final watcher = _ResumeWatcher(() {
      if (!done.isCompleted) {
        done.completeError(const AuthException('Sign-in was cancelled'));
      }
    });
    try {
      await _db.auth.signInWithOAuth(
        provider,
        redirectTo: redirect,
        // Sign up: always list the Google accounts so the user picks one.
        queryParams: {'prompt': 'select_account'},
      );
      final session = await done.future;
      await _enforceGoogleIntent(session.user, register: register);
      if (!register) {
        final step = await _secondStep(session.user);
        if (step != null) throw MfaRequiredException(step);
      }
      return await _profile(session.user);
    } finally {
      await sub.cancel();
      watcher.dispose();
    }
  }, limit: const Duration(minutes: 2));

  // ---------------- reactivation / reports ----------------
  @override
  Future<MfaChallenge> startReactivation(String email) => _guard(() async {
    final e = email.trim();
    await _db.auth.signInWithOtp(email: e, shouldCreateUser: false);
    return MfaChallenge(
      method: MfaMethod.email,
      email: e,
      destination: maskEmail(e),
    );
  });

  @override
  Future<AppUser> finishReactivation(MfaChallenge c, String code) => _guard(
    () async {
      final res = await _db.auth.verifyOTP(
        type: sb.OtpType.email,
        email: c.email,
        token: code.trim(),
      );
      final u = res.user ?? _db.auth.currentUser;
      if (u == null) {
        throw const AuthException('Verification failed, please try again');
      }
      // Only works for accounts the user deactivated (not admin ones).
      await _db.rpc('reactivate_my_account');
      return _profile(u); // still deactivated by an admin -> kDeactivated|admin
    },
  );

  @override
  Future<void> submitReport({
    required String email,
    required String kind,
    required String reasonType,
    required String message,
  }) => _guard(() async {
    await _db.rpc(
      'submit_account_report',
      params: {
        'p_email': email.trim(),
        'p_kind': kind,
        'p_reason_type': reasonType,
        'p_message': message.trim(),
      },
    );
    // "We received your request" email. Never blocks or fails the submit.
    try {
      await _db.functions.invoke(
        'report-email',
        body: {'event': 'received', 'email': email.trim()},
      );
    } catch (_) {}
  });

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _db.auth.resetPasswordForEmail(email.trim()));

  @override
  Future<void> verifyResetCode(String email, String code) => _guard(() async {
    await _db.auth.verifyOTP(
      type: sb.OtpType.recovery,
      email: email.trim(),
      token: code.trim(),
    );
  });

  @override
  Future<void> setNewPassword(String newPassword) => _guard(() async {
    await _db.auth.updateUser(sb.UserAttributes(password: newPassword));
    await _db.auth.signOut();
  });

  @override
  Future<AppUser?> currentUser() => _guard(() async {
    final u = _db.auth.currentUser;
    if (u == null) return null;
    // Back from a web Google redirect: apply the login/register rules now.
    final intent = await _takeIntent();
    if (intent != null) {
      try {
        await _enforceGoogleIntent(u, register: intent == 'register');
      } on AuthException catch (e) {
        pendingAuthNotice = e.message;
        return null; // StartGate opens the login screen, which shows the pop-up
      }
      // A fresh Google login may still need its code.
      if (intent == 'login') {
        try {
          final step = await _secondStep(u);
          if (step != null) {
            pendingMfaChallenge = step;
            return null; // the login screen opens the code screen
          }
        } on AuthException catch (e) {
          pendingAuthNotice = e.message;
          return null;
        }
      }
    }
    // An app restart in the middle of a phone code: the saved session is only
    // half signed in, so it must not open the app.
    final aal = _db.auth.mfa.getAuthenticatorAssuranceLevel();
    if (aal.nextLevel == sb.AuthenticatorAssuranceLevels.aal2 &&
        aal.currentLevel != sb.AuthenticatorAssuranceLevels.aal2) {
      await _quietSignOut();
      return null;
    }
    try {
      return await _profile(u);
    } on AuthException catch (e) {
      if (e.message.startsWith(kBanned) || e.message.startsWith(kDeactivated)) {
        pendingAuthNotice = e.message; // the login screen shows the pop-up
        return null;
      }
      rethrow;
    }
  });

  @override
  Future<void> signOut() => _guard(() => _db.auth.signOut());
}

/// Gives up waiting for the provider a few seconds after the app returns to the
/// foreground without a session (the deep link normally arrives within that time).
class _ResumeWatcher with WidgetsBindingObserver {
  final void Function() onGiveUp;
  Timer? _timer;

  _ResumeWatcher(this.onGiveUp) {
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _timer?.cancel();
    if (state == AppLifecycleState.resumed) {
      _timer = Timer(const Duration(seconds: 12), onGiveUp);
    }
  }

  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
