// All auth logic lives behind AuthService, so the screens never change when
// you swap the mock for a real backend (Firebase or Supabase).

import 'supabase_auth_service.dart';

enum Role { customer, landlord, admin }

extension RoleLabel on Role {
  String get label => switch (this) {
    Role.customer => 'Customer',
    Role.landlord => 'Landlord',
    Role.admin => 'Admin',
  };
}

class AppUser {
  final String username, email;
  final Role role;
  const AppUser(this.username, this.email, this.role);
}

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);
}

/// Codes carried in AuthException.message that the screens turn into friendly
/// pop-ups (instead of showing the raw text).
const kNoAccount = 'NO_ACCOUNT'; // Google login, but this email never registered
const kAccountExists = 'ACCOUNT_EXISTS'; // Google register, but email already has an account
const kBanned = 'BANNED'; // message is 'BANNED|<reason>'
const kEmailExists = 'EMAIL_EXISTS'; // email sign-up with an email already in use
const kDeactivated = 'DEACTIVATED'; // message is 'DEACTIVATED|user' or 'DEACTIVATED|admin'

/// How an email is already registered, so the screens can say the right thing.
enum EmailStatus { none, email, google, both }

/// Set when a web Google redirect was rejected (the page reloaded, so the
/// message is parked here until the login screen shows it).
String? pendingAuthNotice;

// ---------------- Two-step verification (MFA) ----------------

/// How the second step is delivered.
enum MfaMethod { none, email, phone }

/// A code that was just sent and is waiting to be typed in.
class MfaChallenge {
  final MfaMethod method;

  /// Account email (needed to verify an email code).
  final String email;

  /// Masked place the code went to, e.g. a***e@gmail.com or +60•••••6789.
  final String destination;

  /// Phone only: Supabase factor and challenge ids.
  final String? factorId, challengeId;

  const MfaChallenge({
    required this.method,
    required this.email,
    required this.destination,
    this.factorId,
    this.challengeId,
  });

  MfaChallenge withChallenge(String id) => MfaChallenge(
    method: method,
    email: email,
    destination: destination,
    factorId: factorId,
    challengeId: id,
  );
}

/// Thrown by signIn / signInWithGoogle when the password was right but a code
/// is still needed. The login screen opens the code screen with [challenge].
class MfaRequiredException implements Exception {
  final MfaChallenge challenge;
  const MfaRequiredException(this.challenge);
}

/// Web Google sign-in reloads the page; if that login needs a code it is
/// parked here until the login screen can show the code screen.
MfaChallenge? pendingMfaChallenge;

abstract class AuthService {
  /// Creates a pending CUSTOMER account and sends a code to the email.
  /// Landlord accounts are not self-registered: they apply through the
  /// landlord application form and are approved by an admin / the database.
  Future<void> signUp({
    required String username,
    required String email,
    required String password,
  });
  Future<AppUser> verifyCode(String email, String code);
  Future<void> resendCode(String email);
  Future<AppUser> signIn(String email, String password);
  /// [register] = true when called from the Sign up screen. Rules:
  ///  - login (register = false): the Google email MUST already have an account,
  ///    otherwise AuthException(kNoAccount) and nothing is created.
  ///  - register (register = true): the email MUST be new,
  ///    otherwise AuthException(kAccountExists).
  Future<AppUser> signInWithGoogle({bool register = false});

  /// Whether [email] already belongs to an account (and how it signs in).
  Future<EmailStatus> emailStatus(String email);
  Future<void> sendPasswordReset(String email);

  /// Step 1 of reset: checks the emailed code.
  Future<void> verifyResetCode(String email, String code);

  /// Step 2 of reset: sets the new password (after verifyResetCode).
  Future<void> setNewPassword(String newPassword);

  /// Checks the code for a login that threw [MfaRequiredException].
  Future<AppUser> verifyMfa(MfaChallenge c, String code);

  /// Sends a fresh code for [c] and returns the (possibly new) challenge.
  Future<MfaChallenge> resendMfa(MfaChallenge c);

  /// Reactivation of an account the USER deactivated: sends an email code ...
  Future<MfaChallenge> startReactivation(String email);

  /// ... and this checks it, reactivates the account and signs in.
  Future<AppUser> finishReactivation(MfaChallenge c, String code);

  /// Report sent to the admins (works without being signed in).
  /// [kind] = 'unban' | 'reactivate'.
  Future<void> submitReport({
    required String email,
    required String kind,
    required String reasonType,
    required String message,
  });

  /// The signed-in user (restored on app start), or null.
  Future<AppUser?> currentUser();
  Future<void> signOut();
}

class _Rec {
  final String username, password;
  final Role role;
  _Rec(this.username, this.password, this.role);
}

/// In-memory demo backend. Nothing is saved after the app closes.
class MockAuthService implements AuthService {
  static const demoCode = '123456';

  final Map<String, _Rec> _users = {
    'customer@demo.com': _Rec('demo_customer', 'Customer123', Role.customer),
    'landlord@demo.com': _Rec('demo_landlord', 'Landlord123', Role.landlord),
    'admin@demo.com': _Rec('demo_admin', 'Admin1234', Role.admin),
  };
  final Map<String, _Rec> _pending = {};
  String? _resetEmail;

  Future<void> _delay() => Future.delayed(const Duration(milliseconds: 700));
  String _key(String e) => e.trim().toLowerCase();

  @override
  Future<void> signUp({
    required String username,
    required String email,
    required String password,
  }) async {
    await _delay();
    final e = _key(email);
    if (_users.containsKey(e)) {
      throw const AuthException(kEmailExists);
    }
    _pending[e] = _Rec(username.trim(), password, Role.customer);
  }

  @override
  Future<AppUser> verifyCode(String email, String code) async {
    await _delay();
    final e = _key(email);
    final r = _pending[e];
    if (r == null) {
      throw const AuthException('No pending sign-up for this email');
    }
    if (code != demoCode) {
      throw const AuthException('Incorrect code, please try again');
    }
    _pending.remove(e);
    _users[e] = r;
    return AppUser(r.username, e, r.role);
  }

  @override
  Future<void> resendCode(String email) => _delay();

  @override
  Future<AppUser> signIn(String email, String password) async {
    await _delay();
    final e = _key(email);
    final r = _users[e];
    if (r == null || r.password != password) {
      throw const AuthException('Incorrect email or password');
    }
    return AppUser(r.username, e, r.role);
  }

  @override
  Future<AppUser> signInWithGoogle({bool register = false}) async {
    await _delay();
    const e = 'google.user@gmail.com';
    final existing = _users[e];
    if (register && existing != null) throw const AuthException(kAccountExists);
    if (!register && existing == null) throw const AuthException(kNoAccount);
    final r = existing ?? (_users[e] = _Rec('google_user', '', Role.customer));
    return AppUser(r.username, e, r.role);
  }

  @override
  Future<EmailStatus> emailStatus(String email) async {
    await _delay();
    final e = _key(email);
    if (!_users.containsKey(e)) return EmailStatus.none;
    return e.endsWith('@gmail.com') && _users[e]!.password.isEmpty
        ? EmailStatus.google
        : EmailStatus.email;
  }

  @override
  Future<void> sendPasswordReset(String email) =>
      _delay(); // never reveal whether the email exists

  @override
  Future<void> verifyResetCode(String email, String code) async {
    await _delay();
    if (code != demoCode) {
      throw const AuthException('Incorrect code, please try again');
    }
    _resetEmail = _key(email);
  }

  @override
  Future<void> setNewPassword(String newPassword) async {
    await _delay();
    final e = _resetEmail;
    final r = e == null ? null : _users[e];
    if (e != null && r != null) _users[e] = _Rec(r.username, newPassword, r.role);
    _resetEmail = null;
  }

  // The demo backend never asks for a second step, but the screens can still
  // be tried: any challenge is accepted with [demoCode].
  @override
  Future<AppUser> verifyMfa(MfaChallenge c, String code) async {
    await _delay();
    if (code != demoCode) throw const AuthException('That code is not correct.');
    final r = _users[_key(c.email)];
    if (r == null) throw const AuthException('Account not found.');
    return AppUser(r.username, _key(c.email), r.role);
  }

  @override
  Future<MfaChallenge> resendMfa(MfaChallenge c) async {
    await _delay();
    return c;
  }

  @override
  Future<MfaChallenge> startReactivation(String email) async {
    await _delay();
    return MfaChallenge(
      method: MfaMethod.email,
      email: _key(email),
      destination: _key(email),
    );
  }

  @override
  Future<AppUser> finishReactivation(MfaChallenge c, String code) =>
      verifyMfa(c, code);

  @override
  Future<void> submitReport({
    required String email,
    required String kind,
    required String reasonType,
    required String message,
  }) => _delay();

  @override
  Future<AppUser?> currentUser() async => null;

  @override
  Future<void> signOut() async {}
}

/// Real backend. Use MockAuthService() instead to try the screens without Supabase.
final AuthService auth = SupabaseAuthService();
