import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_service.dart';
import 'dialogs.dart';
import 'home_pages.dart';
import 'landlord_pages.dart';
import 'mfa_pages.dart' show MfaCodePage, MfaVerifyPage;
import 'motion.dart';
import 'theme.dart';
import 'validators.dart';

export 'validators.dart' show hasLen, hasCase, hasNum;

// ---------------- Validators ----------------
// The rules live in validators.dart; these names stay for the screens that
// already import them from here.
String? vEmail(String? v) => isEmail(v) ? null : 'Enter a valid email';

String? vPassword(String? v) => vPasswordRules(v);

// ---------------- Shared widgets ----------------
class AuthShell extends StatelessWidget {
  final String title, subtitle;
  final Widget child;
  final bool back;
  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.back = false,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: back ? AppBar() : null,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Floating(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: kPrimary.withAlpha(24),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.home_work_rounded, size: 30, color: kPrimary),
                  ),
                ),
                const SizedBox(height: 14),
                Text(title, style: kHead, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5),
                ),
                const SizedBox(height: 32),
                FadeSlide(child: child),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Underline text field like the mockups.
class UField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final bool secret;
  final int maxLines;
  final TextInputType? type;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final int? maxLength; // also stops typing past the limit
  final List<TextInputFormatter>? formatters;
  final Iterable<String>? autofill;
  final TextInputAction? action;
  final TextCapitalization capitalization;
  const UField({
    super.key,
    required this.controller,
    required this.hint,
    this.secret = false,
    this.maxLines = 1,
    this.type,
    this.validator,
    this.onChanged,
    this.maxLength,
    this.formatters,
    this.autofill,
    this.action,
    this.capitalization = TextCapitalization.none,
  });

  @override
  State<UField> createState() => _UFieldState();
}

class _UFieldState extends State<UField> {
  bool _hide = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    obscureText: widget.secret && _hide,
    maxLines: widget.secret ? 1 : widget.maxLines,
    keyboardType: widget.type,
    validator: widget.validator,
    onChanged: widget.onChanged,
    // Errors appear as soon as the person has typed and left the field.
    autovalidateMode: AutovalidateMode.onUserInteraction,
    maxLength: widget.maxLength,
    inputFormatters: widget.formatters,
    autofillHints: widget.autofill,
    textInputAction: widget.action,
    textCapitalization: widget.capitalization,
    enableSuggestions: !widget.secret,
    autocorrect: !widget.secret,
    style: const TextStyle(fontSize: 14),
    decoration: InputDecoration(
      hintText: widget.hint,
      // Short limits do not need a counter; long text boxes do.
      counterText: (widget.maxLength ?? 0) > 100 ? null : '',
      suffixIcon: widget.secret
          ? IconButton(
              iconSize: 20,
              icon: Icon(
                _hide
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                color: kMuted,
              ),
              onPressed: () => setState(() => _hide = !_hide),
            )
          : null,
    ),
  );
}

class BusyButton extends StatelessWidget {
  final bool busy;
  final String label;
  final VoidCallback? onPressed;
  const BusyButton({
    super.key,
    required this.busy,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) => AnimatedScale(
    // Shrinks slightly while working so the tap feels acknowledged.
    scale: busy ? 0.97 : 1,
    duration: const Duration(milliseconds: 150),
    child: FilledButton(
    onPressed: busy ? () {} : onPressed,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: busy
          ? const SizedBox(
              key: ValueKey('busy'),
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Colors.white,
              ),
            )
          : Text(label, key: const ValueKey('label')),
    ),
    ),
  );
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 18),
    child: Row(
      children: [
        Expanded(child: Divider()),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('Or', style: TextStyle(color: kMuted, fontSize: 12)),
        ),
        Expanded(child: Divider()),
      ],
    ),
  );
}

class SocialButtons extends StatelessWidget {
  final VoidCallback onGoogle;
  const SocialButtons({super.key, required this.onGoogle});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onGoogle,
    icon: const Icon(
      Icons.g_mobiledata_rounded,
      size: 30,
      color: Color(0xFFEA4335),
    ),
    label: const Text('Continue with Google'),
  );
}

class SwitchLine extends StatelessWidget {
  final String text, action;
  final VoidCallback onTap;
  const SwitchLine(this.text, this.action, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(text, style: const TextStyle(color: kMuted, fontSize: 12)),
      TextButton(onPressed: onTap, child: Text(action)),
    ],
  );
}

/// "Are you part of the property?" entry to the landlord application.
class LandlordLink extends StatelessWidget {
  const LandlordLink({super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const LandlordApplyPage())),
      icon: const Icon(Icons.key_rounded, size: 16),
      label: const Text('Are you part of the property? Apply as landlord'),
    ),
  );
}

class CheckLine extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String text;
  const CheckLine(this.value, this.onChanged, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        height: 24,
        width: 24,
        child: Checkbox(
          value: value,
          onChanged: (v) => onChanged(v ?? false),
          visualDensity: VisualDensity.compact,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
    ],
  );
}

// ---------------- Account rule pop-ups ----------------
/// Friendly pop-up for the "one email = one account" rules.
/// Returns true when the user taps the main action (Register / Login).
Future<bool> showAuthNotice(
  BuildContext context,
  String code, {
  String email = '',
}) async {
  if (code.startsWith(kBanned)) {
    final reason = code.contains('|') ? code.substring(code.indexOf('|') + 1).trim() : '';
    final report = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.gavel_rounded, size: 34, color: Colors.red),
        title: const Text('Account banned'),
        content: Text(
          'This account has been banned by an administrator.'
          '\n\nReason: ${reason.isEmpty ? 'No reason was given.' : reason}'
          '\n\nIf you think this is a mistake, you can send a report. '
          'An admin will review it and we will email you the result.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, height: 1.45),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowAlignment: OverflowBarAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Close'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 40)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Report / request unban'),
          ),
        ],
      ),
    );
    if (report == true && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AccountReportPage(kind: 'unban', email: email, banReason: reason),
        ),
      );
    }
    return false;
  }
  if (code.startsWith(kDeactivated)) {
    final byAdmin = code.endsWith('|admin');
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.pause_circle_outline_rounded, size: 34, color: kAccent),
        title: const Text('Account deactivated'),
        content: Text(
          byAdmin
              ? 'This account was deactivated by an administrator. '
                  'Send a report and an admin will review it. We will email you the result.'
              : 'You deactivated this account. To use it again, confirm it is you with a '
                  'code we email to you. Forgot your password? Send a report to the admin instead.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, height: 1.45),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowAlignment: OverflowBarAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('report'),
            child: const Text('Report to admin'),
          ),
          if (!byAdmin)
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop('otp'),
              child: const Text('Reactivate with email code'),
            ),
        ],
      ),
    );
    if (!context.mounted || choice == null) return false;
    if (choice == 'otp') {
      final u = await Navigator.of(context).push<AppUser>(
        MaterialPageRoute(builder: (_) => ReactivateAccountPage(email)),
      );
      if (u != null && context.mounted) goHome(context, u);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AccountReportPage(kind: 'reactivate', email: email),
        ),
      );
    }
    return false;
  }
  final noAccount = code == kNoAccount;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: const Icon(Icons.info_outline_rounded, size: 34, color: kAccent),
      title: Text(noAccount ? 'Account not found' : 'Account already exists'),
      content: Text(
        noAccount
            ? "We couldn't find an account for this Google email. "
                  'You need to create an account first. Tap Register below to sign up.'
            : 'This email is already registered, so a second account cannot be created. '
                  'Please log in instead.',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, height: 1.45),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('OK'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 40)),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(noAccount ? 'Register' : 'Login'),
        ),
      ],
    ),
  );
  return ok == true;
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
  final _shake = GlobalKey<ShakeState>();
  bool _busy = false;
  bool _remember = true; // UI only: Supabase keeps the session by default

  @override
  void initState() {
    super.initState();
    // A web Google redirect that was rejected leaves its reason here.
    final notice = pendingAuthNotice;
    if (notice != null) {
      pendingAuthNotice = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _notice(notice);
      });
    }
    // A web Google redirect that still needs its two-step code.
    final mfa = pendingMfaChallenge;
    if (mfa != null) {
      pendingMfaChallenge = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openMfa(mfa);
      });
    }
  }

  Future<void> _openMfa(MfaChallenge c) async {
    final u = await Navigator.of(context).push<AppUser>(
      MaterialPageRoute(builder: (_) => MfaVerifyPage(c)),
    );
    if (u != null && mounted) goHome(context, u);
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _notice(String code) async {
    final go = await showAuthNotice(context, code, email: _email.text.trim());
    if (!go || !mounted) return;
    // From the login screen the main action is "Register".
    if (code == kNoAccount) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignUpPage()));
    }
  }

  Future<void> _run(Future<AppUser> Function() job) async {
    setState(() => _busy = true);
    try {
      final u = await job();
      if (mounted) goHome(context, u); // RBAC: the account's role decides the screen
    } on MfaRequiredException catch (m) {
      // Password was right; the second step (a code) comes next.
      if (!mounted) return;
      setState(() => _busy = false);
      await _openMfa(m.challenge);
    } on AuthException catch (e) {
      if (!mounted) return;
      _shake.currentState?.shake();
      if (e.message == kNoAccount ||
          e.message == kAccountExists ||
          e.message.startsWith(kDeactivated) ||
          e.message.startsWith(kBanned)) {
        await _notice(e.message);
      } else {
        toast(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    title: 'Welcome Back',
    subtitle: 'Welcome Back, please enter your details',
    child: Form(
      key: _form,
      child: Column(
        children: [
          UField(
            controller: _email,
            hint: 'Email',
            type: TextInputType.emailAddress,
            validator: vEmail,
            maxLength: 254,
            action: TextInputAction.next,
            autofill: const [AutofillHints.email],
          ),
          const SizedBox(height: 6),
          UField(
            controller: _pass,
            hint: 'Password',
            secret: true,
            maxLength: 72,
            action: TextInputAction.done,
            autofill: const [AutofillHints.password],
            validator: (v) =>
                (v == null || v.isEmpty) ? 'Enter your password' : null,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: CheckLine(
                  _remember,
                  (v) => setState(() => _remember = v),
                  'Remember me',
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ForgotPasswordPage(_email.text),
                  ),
                ),
                child: Text(
                  'Forgot Password?',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Shake(
            key: _shake,
            child: BusyButton(
              busy: _busy,
              label: 'Login',
              onPressed: () {
                if (_form.currentState!.validate()) {
                  _run(() => auth.signIn(_email.text, _pass.text));
                } else {
                  _shake.currentState?.shake();
                }
              },
            ),
          ),
          const OrDivider(),
          SocialButtons(
            onGoogle: () => _run(() => auth.signInWithGoogle()),
          ),
          const SizedBox(height: 10),
          SwitchLine(
            "Don't have an account?",
            'Register',
            () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SignUpPage())),
          ),
          const LandlordLink(),
        ],
      ),
    ),
  );
}

// ---------------- Sign up (customers) ----------------
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  final _shake = GlobalKey<ShakeState>();
  bool _busy = false, _terms = false;
  String? _emailError; // "already registered" shown under the email field

  @override
  void dispose() {
    for (final c in [_email, _pass, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _emailTaken(String text) {
    setState(() => _emailError = text);
    // Re-run validation so the message appears under the field.
    WidgetsBinding.instance.addPostFrameCallback((_) => _form.currentState?.validate());
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) {
      _shake.currentState?.shake();
      return;
    }
    if (!_terms) {
      _shake.currentState?.shake();
      toast(context, 'Please agree to the Terms and conditions');
      return;
    }
    final email = _email.text.trim();
    // A typo here would send the code to the wrong inbox, so ask first.
    final go = await confirmDialog(
      context,
      title: 'Create your account?',
      icon: Icons.mark_email_read_outlined,
      confirm: 'Send code',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'We will email a 6-digit code to:',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            email,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 8),
          const Text(
            'Is this email correct?',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: kMuted),
          ),
        ],
      ),
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {

      // One email = one account, whichever way it was created before.
      final status = await auth.emailStatus(email);
      if (status == EmailStatus.email || status == EmailStatus.both) {
        _emailTaken('This email is already registered. Please log in instead.');
        return;
      }
      if (status == EmailStatus.google) {
        _emailTaken(
          'This email is already registered with Google. '
          'Go back and use Continue with Google to log in.',
        );
        return;
      }

      // The design has no username field, so derive one from the email.
      final name = email.split('@').first.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
      await auth.signUp(username: name, email: email, password: _pass.text);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => OtpPage(email, OtpMode.signup)),
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.message == kEmailExists) {
        _emailTaken('This email is already registered. Please log in instead.');
      } else {
        toast(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _social(Future<AppUser> Function() job) async {
    setState(() => _busy = true);
    try {
      final u = await job();
      if (mounted) goHome(context, u);
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.message.startsWith(kBanned) || e.message.startsWith(kDeactivated)) {
        await showAuthNotice(context, e.message);
      } else if (e.message == kAccountExists) {
        // Main action is "Login": go back to the login screen.
        final go = await showAuthNotice(context, e.message);
        if (go && mounted) Navigator.of(context).pop();
      } else {
        toast(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    title: 'Start Your Journey with Us',
    subtitle: 'Please provide additional information for registration',
    back: true,
    child: Form(
      key: _form,
      child: Column(
        children: [
          UField(
            controller: _email,
            hint: 'Email',
            type: TextInputType.emailAddress,
            maxLength: 254,
            action: TextInputAction.next,
            validator: (v) => _emailError ?? vEmail(v),
            onChanged: (_) {
              if (_emailError != null) setState(() => _emailError = null);
            },
          ),
          const SizedBox(height: 6),
          UField(
            controller: _pass,
            hint: 'Create Password',
            secret: true,
            maxLength: 72,
            action: TextInputAction.next,
            validator: vPassword,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: StrengthMeter(_pass.text)),
          const SizedBox(height: 6),
          UField(
            controller: _confirm,
            hint: 'Confirm Password',
            secret: true,
            maxLength: 72,
            validator: (v) => v == _pass.text ? null : 'Passwords do not match',
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: CheckLine(
              _terms,
              (v) => setState(() => _terms = v),
              'I agree to Terms and condition',
            ),
          ),
          const SizedBox(height: 18),
          Shake(
            key: _shake,
            child: BusyButton(busy: _busy, label: 'Create account', onPressed: _create),
          ),
          const OrDivider(),
          SocialButtons(
            onGoogle: () => _social(() => auth.signInWithGoogle(register: true)),
          ),
          const SizedBox(height: 10),
          SwitchLine('Have an account?', 'Login', () => Navigator.of(context).pop()),
          const LandlordLink(),
        ],
      ),
    ),
  );
}

// ---------------- Forgot password: confirm email ----------------
class ForgotPasswordPage extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordPage(this.initialEmail, {super.key});
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail.trim());
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    final go = await confirmDialog(
      context,
      title: 'Send reset code?',
      icon: Icons.lock_reset_rounded,
      confirm: 'Send code',
      body: Text(
        'A password reset code will be emailed to\n$email',
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, height: 1.45),
      ),
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      // No account, no code: do not send an OTP to an email that never registered.
      final status = await auth.emailStatus(email);
      if (!mounted) return;
      if (status == EmailStatus.none) {
        setState(() => _busy = false);
        final signUp = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.info_outline_rounded, size: 34, color: kAccent),
            title: const Text('No account found'),
            content: Text(
              'There is no NestFinder account for $email. '
              'Check the spelling, or create an account first.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('OK'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Register'),
              ),
            ],
          ),
        );
        if (signUp == true && mounted) {
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SignUpPage()));
        }
        return;
      }
      if (status == EmailStatus.google) {
        toast(context, 'This account signs in with Google, so it has no password to reset.');
        return;
      }
      await auth.sendPasswordReset(email);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => OtpPage(email, OtpMode.reset)),
      );
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    title: 'Confirm your email',
    subtitle:
        "Enter your account's email, and we'll send a password\nreset code.",
    back: true,
    child: Form(
      key: _form,
      child: Column(
        children: [
          UField(
            controller: _email,
            hint: 'Enter your email',
            type: TextInputType.emailAddress,
            maxLength: 254,
            validator: vEmail,
          ),
          const SizedBox(height: 16),
          BusyButton(busy: _busy, label: 'Send Code', onPressed: _send),
        ],
      ),
    ),
  );
}

// ---------------- OTP ----------------
enum OtpMode { signup, reset }

class OtpField extends StatefulWidget {
  final int length;
  final ValueChanged<String> onChanged;
  final bool error; // red underline
  const OtpField({
    super.key,
    this.length = 6,
    required this.onChanged,
    this.error = false,
  });
  @override
  State<OtpField> createState() => OtpFieldState();
}

/// Public so a page can call `key.currentState?.shake()` after a wrong code
/// and `clear()` to start over.
class OtpFieldState extends State<OtpField> {
  final _c = TextEditingController();
  final _f = FocusNode();
  final _shake = GlobalKey<ShakeState>();

  void shake() => _shake.currentState?.shake();

  void clear() {
    _c.clear();
    setState(() {});
    widget.onChanged('');
    _f.requestFocus();
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _c.text;
    return Shake(
      key: _shake,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _f.requestFocus,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    width: 36,
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: widget.error
                              ? Colors.red
                              : (i == text.length ? context.accent : context.line),
                          width: i == text.length || widget.error ? 2 : 1,
                        ),
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      transitionBuilder: (c, a) => ScaleTransition(
                        scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                        child: FadeTransition(opacity: a, child: c),
                      ),
                      child: Text(
                        i < text.length ? text[i] : '',
                        key: ValueKey('$i-${i < text.length ? text[i] : ''}'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            // Invisible field that actually receives the typing.
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    controller: _c,
                    focusNode: _f,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: widget.length,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (v) {
                      setState(() {});
                      widget.onChanged(v);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OtpPage extends StatefulWidget {
  final String email;
  final OtpMode mode;
  const OtpPage(this.email, this.mode, {super.key});
  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  static const _len = 6; // Supabase's default email OTP length
  String _code = '';
  int _wait = 60;
  Timer? _timer;
  bool _busy = false;
  String? _error;
  final _otp = GlobalKey<OtpFieldState>();

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _wait = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.mode == OtpMode.signup) {
        final u = await auth.verifyCode(widget.email, _code);
        if (mounted) goHome(context, u);
      } else {
        await auth.verifyResetCode(widget.email, _code);
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const NewPasswordPage()),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        _otp.currentState?.shake();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      if (widget.mode == OtpMode.signup) {
        await auth.resendCode(widget.email);
      } else {
        await auth.sendPasswordReset(widget.email);
      }
      if (!mounted) return;
      _startTimer();
      toast(context, 'A new code has been sent');
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    title: 'Verify OTP',
    subtitle: widget.mode == OtpMode.signup
        ? 'Enter the OTP sent to your email to complete the account\nverification'
        : 'Enter the OTP sent to your email to reset your password',
    back: true,
    child: Column(
      children: [
        OtpField(
          key: _otp,
          length: _len,
          error: _error != null,
          onChanged: (v) => setState(() {
            _code = v;
            _error = null;
          }),
        ),
        AnimatedMessage(_error),
        const SizedBox(height: 28),
        Text(
          'A code has been sent to ${widget.email}.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 4),
        _wait > 0
            ? Text(
                'Resend in 00:${_wait.toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              )
            : TextButton(onPressed: _resend, child: const Text('Resend code')),
        const SizedBox(height: 18),
        BusyButton(
          busy: _busy,
          label: 'Continue',
          onPressed: _code.length == _len ? _verify : null,
        ),
      ],
    ),
  );
}

// ---------------- Create new password ----------------
class NewPasswordPage extends StatefulWidget {
  const NewPasswordPage({super.key});
  @override
  State<NewPasswordPage> createState() => _NewPasswordPageState();
}

class _NewPasswordPageState extends State<NewPasswordPage> {
  final _form = GlobalKey<FormState>();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final go = await confirmDialog(
      context,
      title: 'Save new password?',
      icon: Icons.lock_outline_rounded,
      confirm: 'Save',
      body: const Text(
        'Your old password will stop working. You will log in again with the new one.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, height: 1.45),
      ),
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      await auth.setNewPassword(_pw.text);
      if (!mounted) return;
      toast(context, 'Password updated. Please log in.');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (_) => false,
      );
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _req(bool ok, String t) => RequirementLine(ok, t);

  @override
  Widget build(BuildContext context) => AuthShell(
    title: 'Create new password',
    subtitle: 'Welcome back! Please enter your details',
    back: true,
    child: Form(
      key: _form,
      child: Column(
        children: [
          UField(
            controller: _pw,
            hint: 'Create new password',
            secret: true,
            maxLength: 72,
            validator: vPassword,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: StrengthMeter(_pw.text)),
          const SizedBox(height: 6),
          UField(
            controller: _pw2,
            hint: 'Confirm password',
            secret: true,
            maxLength: 72,
            validator: (v) => v == _pw.text ? null : 'Passwords do not match',
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Password must have :',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                _req(hasLen(_pw.text), 'Password must have at least 8 characters.'),
                _req(hasCase(_pw.text), 'Combination of Upper and Lowercase Letters'),
                _req(hasNum(_pw.text), 'At least one number'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          BusyButton(busy: _busy, label: 'Continue', onPressed: _save),
        ],
      ),
    ),
  );
}


// ---------------- Report to admin (unban / reactivation) ----------------
const kReportReasons = <String, List<String>>{
  'unban': [
    'I did not break any rules',
    'It was a misunderstanding',
    'My account was hacked',
    'I will follow the rules from now on',
    'Other',
  ],
  'reactivate': [
    'I want my account back',
    'I forgot my password',
    'It was deactivated by mistake',
    'Other',
  ],
};

class AccountReportPage extends StatefulWidget {
  /// 'unban' | 'reactivate'
  final String kind;
  final String email, banReason;
  const AccountReportPage({
    super.key,
    required this.kind,
    this.email = '',
    this.banReason = '',
  });
  @override
  State<AccountReportPage> createState() => _AccountReportPageState();
}

class _AccountReportPageState extends State<AccountReportPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  final _msg = TextEditingController();
  late String _type = kReportReasons[widget.kind]!.first;
  bool _busy = false;

  bool get _unban => widget.kind == 'unban';

  @override
  void dispose() {
    _email.dispose();
    _msg.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await auth.submitReport(
        email: _email.text,
        kind: widget.kind,
        reasonType: _type,
        message: _msg.text,
      );
      if (!mounted) return;
      await successDialog(
        context,
        title: 'Report sent',
        message:
            'An admin will review your report. We will email ${_email.text.trim()} '
            'to tell you whether your account was ${_unban ? 'unbanned' : 'reactivated'}.',
        button: 'OK',
      );
      if (mounted) Navigator.of(context).pop();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    title: _unban ? 'Request to be unbanned' : 'Request reactivation',
    subtitle: _unban
        ? 'Tell the admin why your ban should be lifted.'
        : 'Tell the admin why your account should be reactivated.',
    back: true,
    child: Form(
      key: _form,
      child: Column(
        children: [
          if (widget.banReason.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Ban reason: ${widget.banReason}',
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
          ],
          UField(
            controller: _email,
            hint: 'Account email',
            type: TextInputType.emailAddress,
            maxLength: 254,
            validator: vEmail,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _type,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Type of report'),
            items: [
              for (final r in kReportReasons[widget.kind]!)
                DropdownMenuItem(value: r, child: Text(r)),
            ],
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          const SizedBox(height: 14),
          UField(
            controller: _msg,
            hint: 'Explain your reason (at least 10 characters)',
            maxLines: 4,
            maxLength: 1000,
            validator: (v) => vLength(v, min: 10, max: 1000, what: 'Reason'),
          ),
          const SizedBox(height: 16),
          BusyButton(busy: _busy, label: 'Send report', onPressed: _send),
        ],
      ),
    ),
  );
}

// ---------------- Reactivate a deactivated account with an email code ----------------
class ReactivateAccountPage extends StatefulWidget {
  final String email;
  const ReactivateAccountPage(this.email, {super.key});
  @override
  State<ReactivateAccountPage> createState() => _ReactivateAccountPageState();
}

class _ReactivateAccountPageState extends State<ReactivateAccountPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final c = await auth.startReactivation(_email.text);
      if (!mounted) return;
      final u = await Navigator.of(context).push<AppUser>(
        MaterialPageRoute(
          builder: (_) => MfaCodePage<AppUser>(
            challenge: c,
            title: 'Reactivate your account',
            onVerify: auth.finishReactivation,
            onResend: (c) => auth.startReactivation(c.email),
          ),
        ),
      );
      if (u != null && mounted) Navigator.of(context).pop(u);
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.message.startsWith(kDeactivated)) {
        toast(context, 'An admin deactivated this account. Please send a report instead.');
      } else {
        toast(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    title: 'Reactivate your account',
    subtitle: "Enter the account's email and we'll send a 6-digit code.",
    back: true,
    child: Form(
      key: _form,
      child: Column(
        children: [
          UField(
            controller: _email,
            hint: 'Account email',
            type: TextInputType.emailAddress,
            maxLength: 254,
            validator: vEmail,
          ),
          const SizedBox(height: 16),
          BusyButton(busy: _busy, label: 'Send code', onPressed: _send),
        ],
      ),
    ),
  );
}
