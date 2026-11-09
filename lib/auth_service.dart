// All auth logic lives behind AuthService, so the screens never change when
// you swap the mock for a real backend (Firebase or Supabase).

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

abstract class AuthService {
  /// Creates a pending account and sends a 6-digit code to the email.
  Future<void> signUp({required String username, required String email, required String password, required Role role});
  Future<AppUser> verifyCode(String email, String code);
  Future<void> resendCode(String email);
  Future<AppUser> signIn(String email, String password);
  Future<AppUser> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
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

  Future<void> _delay() => Future.delayed(const Duration(milliseconds: 700));
  String _key(String e) => e.trim().toLowerCase();

  @override
  Future<void> signUp({required String username, required String email, required String password, required Role role}) async {
    await _delay();
    final e = _key(email);
    if (role == Role.admin) throw const AuthException('Admin accounts cannot be self-registered');
    if (_users.containsKey(e)) throw const AuthException('An account with this email already exists');
    _pending[e] = _Rec(username.trim(), password, role);
  }

  @override
  Future<AppUser> verifyCode(String email, String code) async {
    await _delay();
    final e = _key(email);
    final r = _pending[e];
    if (r == null) throw const AuthException('No pending sign-up for this email');
    if (code != demoCode) throw const AuthException('Incorrect code, please try again');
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
    if (r == null || r.password != password) throw const AuthException('Incorrect email or password');
    return AppUser(r.username, e, r.role);
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    await _delay();
    const e = 'google.user@gmail.com';
    final r = _users.putIfAbsent(e, () => _Rec('google_user', '', Role.customer));
    return AppUser(r.username, e, r.role);
  }

  @override
  Future<void> sendPasswordReset(String email) => _delay(); // never reveal whether the email exists
}

/// Swap this line for FirebaseAuthService() or SupabaseAuthService() later.
final AuthService auth = MockAuthService();
