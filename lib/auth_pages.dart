import 'dart:async';
import 'dart:math' show pi, sin;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'auth_service.dart';
import 'home_pages.dart';
import 'theme.dart';

// ---------------- Validators ----------------
String? vUsername(String? v) {
  final s = v?.trim() ?? '';
  if (s.length < 3) return 'At least 3 characters';
  if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(s)) return 'Letters, numbers and _ only';
  return null;
}

String? vEmail(String? v) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email';

String? vPassword(String? v) {
  final s = v ?? '';
  if (s.length < 8) return 'At least 8 characters';
  if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) return 'Use letters and numbers';
  return null;
}

double passwordStrength(String s) =>
    ([s.length >= 8, RegExp(r'[a-z]').hasMatch(s) && RegExp(r'[A-Z]').hasMatch(s), RegExp(r'\d').hasMatch(s), RegExp(r'[^A-Za-z0-9]').hasMatch(s)]
            .where((b) => b)
            .length) /
    4;

// ---------------- Shared widgets ----------------
class AuthScaffold extends StatelessWidget {
  final String title, subtitle;
  final Widget child;
  final bool back;
  const AuthScaffold({super.key, required this.title, required this.subtitle, required this.child, this.back = false});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            Container(
              height: 230,
              width: double.infinity,
              decoration: const BoxDecoration(gradient: kGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(40))),
              child: SafeArea(
                child: Stack(children: [
                  if (back) const Positioned(left: 8, top: 4, child: BackButton(color: Colors.white)),
                  Center(
                    child: FadeSlide(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: Colors.white.withAlpha(45), shape: BoxShape.circle),
                          child: const Icon(Icons.home_work_rounded, size: 40, color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        Text(title, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                        Text(subtitle, style: const TextStyle(color: Colors.white70)),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
            Padding(padding: const EdgeInsets.all(24), child: FadeSlide(index: 2, child: child)),
          ]),
        ),
      );
}

class BusyButton extends StatelessWidget {
  final bool busy;
  final String label;
  final VoidCallback? onPressed;
  const BusyButton({super.key, required this.busy, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? () {} : onPressed,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: busy
              ? const SizedBox(key: ValueKey('busy'), height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
              : Text(label, key: const ValueKey('label')),
        ),
      );
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Row(children: [
          Expanded(child: Divider()),
          Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or', style: TextStyle(color: Colors.black45))),
          Expanded(child: Divider()),
        ]),
      );
}

class GoogleButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  const GoogleButton(this.label, this.onPressed, {super.key});
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.g_mobiledata_rounded, size: 34, color: kAccent),
        label: Text(label, style: const TextStyle(color: kInk, fontWeight: FontWeight.w600)),
      );
}

// ---------------- Login ----------------
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false, _hide = true;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _run(Future<AppUser> Function() job) async {
    setState(() => _busy = true);
    try {
      final u = await job();
      if (mounted) goHome(context, u); // RBAC: the account's role decides the screen
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
        title: 'Welcome back',
        subtitle: 'Log in to NestFinder',
        child: Form(
          key: _form,
          child: Column(children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              validator: vEmail,
              decoration: const InputDecoration(hintText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _pass,
              obscureText: _hide,
              validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
              decoration: InputDecoration(
                hintText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => showResetDialog(context, _email.text), child: const Text('Forgot password?')),
            ),
            BusyButton(
              busy: _busy,
              label: 'Log in',
              onPressed: () {
                if (_form.currentState!.validate()) _run(() => auth.signIn(_email.text, _pass.text));
              },
            ),
            const OrDivider(),
            GoogleButton('Continue with Google', () => _run(auth.signInWithGoogle)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignUpPage())),
              child: const Text('New here? Create an account'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Demo logins (remove later)\ncustomer@demo.com / Customer123\nlandlord@demo.com / Landlord123\nadmin@demo.com / Admin1234',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black45, fontSize: 12),
            ),
          ]),
        ),
      );
}

// ---------------- Sign up ----------------
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  Role _role = Role.customer;
  bool _busy = false, _hide = true;

  @override
  void dispose() {
    for (final c in [_name, _email, _pass, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await auth.signUp(username: _name.text, email: _email.text, password: _pass.text, role: _role);
      if (!mounted) return;
      final user = await showVerifyDialog(context, _email.text.trim());
      if (user != null && mounted) goHome(context, user);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      final u = await auth.signInWithGoogle();
      if (mounted) goHome(context, u);
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthScaffold(
        title: 'Create account',
        subtitle: 'Join NestFinder today',
        back: true,
        child: Form(
          key: _form,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(children: [
            SegmentedButton<Role>(
              segments: const [
                ButtonSegment(value: Role.customer, label: Text('Customer'), icon: Icon(Icons.school_rounded)),
                ButtonSegment(value: Role.landlord, label: Text('Landlord'), icon: Icon(Icons.key_rounded)),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              validator: vUsername,
              decoration: const InputDecoration(hintText: 'Username', prefixIcon: Icon(Icons.person_outline_rounded)),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              validator: vEmail,
              decoration: const InputDecoration(hintText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _pass,
              obscureText: _hide,
              validator: vPassword,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: passwordStrength(_pass.text)),
              duration: const Duration(milliseconds: 300),
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                borderRadius: BorderRadius.circular(6),
                color: Color.lerp(Colors.red, Colors.green, v),
                backgroundColor: Colors.black12,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirm,
              obscureText: _hide,
              validator: (v) => v == _pass.text ? null : 'Passwords do not match',
              decoration: const InputDecoration(hintText: 'Confirm password', prefixIcon: Icon(Icons.lock_reset_rounded)),
            ),
            const SizedBox(height: 22),
            BusyButton(busy: _busy, label: 'Create account', onPressed: _create),
            const OrDivider(),
            GoogleButton('Sign up with Google', _google),
            const SizedBox(height: 8),
            const Text('Admin accounts are created by the system, not here.', style: TextStyle(color: Colors.black45, fontSize: 12)),
          ]),
        ),
      );
}

// ---------------- Email verification pop-up ----------------
Future<AppUser?> showVerifyDialog(BuildContext context, String email) =>
    showDialog<AppUser>(context: context, barrierDismissible: false, builder: (_) => VerifyDialog(email));

class VerifyDialog extends StatefulWidget {
  final String email;
  const VerifyDialog(this.email, {super.key});
  @override
  State<VerifyDialog> createState() => _VerifyDialogState();
}

class _VerifyDialogState extends State<VerifyDialog> with SingleTickerProviderStateMixin {
  final _code = TextEditingController();
  late final AnimationController _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
  Timer? _timer;
  int _wait = 30;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _wait = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final u = await auth.verifyCode(widget.email, _code.text);
      if (mounted) Navigator.pop(context, u);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        _shake.forward(from: 0);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    await auth.resendCode(widget.email);
    if (!mounted) return;
    _startTimer();
    toast(context, 'A new code has been sent');
  }

  @override
  Widget build(BuildContext context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(gradient: kGradient, shape: BoxShape.circle),
              child: const Icon(Icons.mark_email_read_rounded, color: Colors.white, size: 34),
            ),
            const SizedBox(height: 16),
            const Text('Verify your email', style: kSub),
            const SizedBox(height: 6),
            Text('We sent a 6-digit code to\n${widget.email}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 18),
            AnimatedBuilder(
              animation: _shake,
              builder: (_, child) => Transform.translate(offset: Offset(sin(_shake.value * pi * 6) * 10 * (1 - _shake.value), 0), child: child),
              child: TextField(
                controller: _code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.w800),
                decoration: InputDecoration(counterText: '', hintText: '••••••', errorText: _error),
                onChanged: (_) => setState(() => _error = null),
              ),
            ),
            const SizedBox(height: 16),
            BusyButton(busy: _busy, label: 'Verify', onPressed: _code.text.length == 6 ? _verify : null),
            TextButton(onPressed: _wait <= 0 ? _resend : null, child: Text(_wait <= 0 ? 'Resend code' : 'Resend in ${_wait}s')),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            const Text('Demo code: 123456', style: TextStyle(color: Colors.black38, fontSize: 12)),
          ]),
        ),
      );
}

// ---------------- Reset password pop-up ----------------
Future<void> showResetDialog(BuildContext context, String email) =>
    showDialog(context: context, builder: (_) => ResetDialog(email));

class ResetDialog extends StatefulWidget {
  final String initialEmail;
  const ResetDialog(this.initialEmail, {super.key});
  @override
  State<ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<ResetDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail.trim());
  bool _busy = false, _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await auth.sendPasswordReset(_email.text);
    if (mounted) {
      setState(() {
        _busy = false;
        _sent = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 300),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: _sent
                  ? Column(key: const ValueKey('ok'), mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.mark_email_unread_rounded, size: 52, color: kPrimary),
                      const SizedBox(height: 12),
                      const Text('Check your inbox', style: kSub),
                      const SizedBox(height: 6),
                      Text('If an account exists for ${_email.text.trim()}, a reset link has been sent.',
                          textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
                      const SizedBox(height: 18),
                      FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
                    ])
                  : Form(
                      key: _form,
                      child: Column(key: const ValueKey('form'), mainAxisSize: MainAxisSize.min, children: [
                        const Text('Reset password', style: kSub),
                        const SizedBox(height: 6),
                        const Text('Enter your email and we will send you a reset link.',
                            textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          validator: vEmail,
                          decoration: const InputDecoration(hintText: 'Email', prefixIcon: Icon(Icons.mail_outline_rounded)),
                        ),
                        const SizedBox(height: 16),
                        BusyButton(busy: _busy, label: 'Send reset link', onPressed: _send),
                        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                      ]),
                    ),
            ),
          ),
        ),
      );
}
