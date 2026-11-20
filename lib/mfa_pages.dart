import 'dart:async';

import 'package:flutter/material.dart';

import 'auth_pages.dart' show AuthShell, BusyButton, OtpField, OtpFieldState, UField;
import 'auth_service.dart';
import 'dialogs.dart';
import 'home_pages.dart' show toast;
import 'mfa_service.dart';
import 'motion.dart';
import 'strings.dart';
import 'theme.dart';
import 'validators.dart';

// =====================================================================
// Two-step verification screens
//   MfaCodePage     - type the 6-digit code (used by every flow below)
//   MfaVerifyPage   - the code step at login
//   TwoStepPage     - Settings > Login and security > Two-step verification
//   PhoneSetupPage  - add and verify a mobile number (also from Edit profile)
// =====================================================================

String _doneLabel(BuildContext c) => c.lang == 'ms' ? 'Selesai' : 'Done';

/// Generic "enter the code we sent you" screen. Pops with the value returned
/// by [onVerify] when the code is right, or with null if the person backs out.
class MfaCodePage<T> extends StatefulWidget {
  final MfaChallenge challenge;
  final Future<T> Function(MfaChallenge c, String code) onVerify;
  final Future<MfaChallenge> Function(MfaChallenge c) onResend;
  final String? title, subtitle;

  /// At login: backing out also signs the half-logged-in person out.
  final bool login;

  const MfaCodePage({
    super.key,
    required this.challenge,
    required this.onVerify,
    required this.onResend,
    this.title,
    this.subtitle,
    this.login = false,
  });

  @override
  State<MfaCodePage<T>> createState() => _MfaCodePageState<T>();
}

class _MfaCodePageState<T> extends State<MfaCodePage<T>> {
  static const _len = 6;
  static const _maxTries = 5;
  late MfaChallenge _c = widget.challenge;
  final _otp = GlobalKey<OtpFieldState>();
  String _code = '';
  String? _error;
  bool _busy = false;
  int _wait = 60, _fails = 0;
  DateTime? _lockUntil;
  Timer? _timer;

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
    final lock = _lockUntil;
    if (lock != null && DateTime.now().isBefore(lock)) {
      final s = lock.difference(DateTime.now()).inSeconds + 1;
      setState(() => _error = context.trn('mfa_too_many', {'s': '$s'}));
      _otp.currentState?.shake();
      return;
    }
    if (_code.length != _len) {
      setState(() => _error = context.tr('mfa_6digits'));
      _otp.currentState?.shake();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.onVerify(_c, _code);
      if (mounted) Navigator.of(context).pop<T>(result);
    } on AuthException catch (e) {
      if (!mounted) return;
      // Too many wrong tries in a row pauses the button for 30 seconds.
      if (++_fails >= _maxTries) {
        _fails = 0;
        _lockUntil = DateTime.now().add(const Duration(seconds: 30));
      }
      _otp.currentState?.clear();
      _otp.currentState?.shake();
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      final next = await widget.onResend(_c);
      if (!mounted) return;
      _c = next; // phone codes get a new challenge id
      _otp.currentState?.clear();
      _startTimer();
      toast(context, context.tr('mfa_new_code'));
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = _c.method == MfaMethod.phone;
    return PopScope(
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && result == null && widget.login) {
          unawaited(auth.signOut().catchError((_) {}));
        }
      },
      child: AuthShell(
        title: widget.title ?? context.tr('mfa_enter_code'),
        subtitle:
            widget.subtitle ?? context.trn('mfa_sent_to', {'dest': _c.destination}),
        back: true,
        child: Column(
          children: [
            PopIn(
              child: Icon(
                phone ? Icons.sms_outlined : Icons.mark_email_unread_outlined,
                size: 40,
                color: kPrimary,
              ),
            ),
            const SizedBox(height: 18),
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
            const SizedBox(height: 22),
            BusyButton(busy: _busy, label: context.tr('mfa_verify'), onPressed: _verify),
            const SizedBox(height: 12),
            _wait > 0
                ? Text(
                    context.trn('mfa_resend_in', {'s': '$_wait'}),
                    style: const TextStyle(color: kMuted, fontSize: 12),
                  )
                : TextButton(onPressed: _resend, child: Text(context.tr('mfa_resend'))),
            if (widget.login)
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: Text(context.tr('mfa_use_other')),
              ),
          ],
        ),
      ),
    );
  }
}

/// The code step shown after a correct password. Pops with the signed-in user.
class MfaVerifyPage extends StatelessWidget {
  final MfaChallenge challenge;
  const MfaVerifyPage(this.challenge, {super.key});

  @override
  Widget build(BuildContext context) => MfaCodePage<AppUser>(
    challenge: challenge,
    login: true,
    title: context.tr('mfa_login_title'),
    subtitle:
        '${context.tr('mfa_login_sub')}\n${context.trn('mfa_sent_to', {'dest': challenge.destination})}',
    onVerify: auth.verifyMfa,
    onResend: auth.resendMfa,
  );
}

// ---------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------

class TwoStepPage extends StatefulWidget {
  const TwoStepPage({super.key});
  @override
  State<TwoStepPage> createState() => _TwoStepPageState();
}

class _TwoStepPageState extends State<TwoStepPage> {
  MfaStatus? _s;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await MfaService.status();
    if (mounted) setState(() => _s = s);
  }

  Future<void> _guarded(Future<void> Function() job) async {
    if (_busy) return; // ignore double taps while something is running
    setState(() => _busy = true);
    try {
      await job();
    } on AuthException catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
      await _load();
    }
  }

  Future<void> _enableEmail() => _guarded(() async {
    final dest = maskEmail(MfaService.accountEmail);
    final ok = await confirmDialog(
      context,
      title: context.tr('mfa_email_confirm_title'),
      icon: Icons.mark_email_read_outlined,
      confirm: context.tr('mfa_send_code'),
      cancel: context.tr('cancel'),
      body: Text(
        context.trn('mfa_email_confirm_body', {'dest': dest}),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, height: 1.45),
      ),
    );
    if (!ok || !mounted) return;
    final c = await MfaService.startEmail();
    if (!mounted) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MfaCodePage<bool>(
          challenge: c,
          onVerify: (c, code) async {
            await MfaService.confirmEmail(c, code);
            return true;
          },
          onResend: MfaService.resend,
        ),
      ),
    );
    if (done == true && mounted) {
      await successDialog(
        context,
        title: context.tr('mfa_success'),
        message: context.tr('mfa_enabled_email'),
        button: _doneLabel(context),
      );
    }
  });

  Future<void> _enablePhone() async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PhoneSetupPage()),
    );
    if (done == true) await _load();
  }

  Future<void> _disable() => _guarded(() async {
    final s = _s;
    if (s == null) return;
    final ok = await confirmDialog(
      context,
      title: context.tr('mfa_disable_title'),
      icon: Icons.shield_outlined,
      confirm: context.tr('mfa_send_code'),
      cancel: context.tr('cancel'),
      danger: true,
      body: Text(
        context.tr('mfa_disable_body'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, height: 1.45),
      ),
    );
    if (!ok || !mounted) return;
    final c = await MfaService.startDisable(s);
    if (!mounted) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MfaCodePage<bool>(
          challenge: c,
          onVerify: (c, code) async {
            await MfaService.confirmDisable(s, c, code);
            return true;
          },
          onResend: MfaService.resend,
        ),
      ),
    );
    if (done == true && mounted) {
      await successDialog(
        context,
        title: context.tr('mfa_success'),
        message: context.tr('mfa_disabled_msg'),
        button: _doneLabel(context),
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final method = s?.method ?? MfaMethod.none;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('mfa_title'))),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _busy || s == null
                ? const LinearProgressIndicator(minHeight: 3)
                : const SizedBox(height: 3, width: double.infinity),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                FadeSlide(
                  child: _StatusCard(on: method != MfaMethod.none, text: context.tr('mfa_sub')),
                ),
                const SizedBox(height: 16),
                FadeSlide(
                  index: 1,
                  child: _MethodCard(
                    icon: Icons.mark_email_unread_outlined,
                    title: context.tr('mfa_email_title'),
                    desc: context.tr('mfa_email_desc'),
                    on: method == MfaMethod.email,
                    locked: method == MfaMethod.phone,
                    enabled: s != null && !_busy,
                    onChanged: (v) => v ? _enableEmail() : _disable(),
                  ),
                ),
                // Phone codes are no longer offered. Anyone who already set one up
                // still sees it here so they can turn it off.
                if (method == MfaMethod.phone) ...[
                const SizedBox(height: 12),
                  FadeSlide(
                    index: 2,
                    child: _MethodCard(
                      icon: Icons.sms_outlined,
                      title: context.tr('mfa_phone_title'),
                      desc: method == MfaMethod.phone && s?.phone != null
                          ? '${context.tr('phone_verified')}: ${maskPhone(s!.phone!)}'
                          : context.tr('mfa_phone_desc'),
                      on: method == MfaMethod.phone,
                      locked: method == MfaMethod.email,
                      enabled: s != null && !_busy,
                      onChanged: (v) => v ? _enablePhone() : _disable(),
                    ),
                  ),
                ],
                if (method != MfaMethod.none)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      context.tr('mfa_turn_off_first'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11.5, color: kMuted),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final bool on;
  final String text;
  const _StatusCard({required this.on, required this.text});

  @override
  Widget build(BuildContext context) {
    final color = on ? const Color(0xFF16A34A) : kMuted;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
              child: c,
            ),
            child: Icon(
              on ? Icons.verified_user_rounded : Icons.shield_outlined,
              key: ValueKey(on),
              size: 34,
              color: color,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  on ? context.tr('mfa_on') : context.tr('mfa_off'),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color),
                ),
                const SizedBox(height: 2),
                Text(text, style: const TextStyle(fontSize: 12.5, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MethodCard extends StatelessWidget {
  final IconData icon;
  final String title, desc;
  final bool on, locked, enabled;
  final ValueChanged<bool> onChanged;
  const _MethodCard({
    required this.icon,
    required this.title,
    required this.desc,
    required this.on,
    required this.locked,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 250),
    padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
    decoration: BoxDecoration(
      color: context.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: on ? kPrimary : context.line, width: on ? 1.6 : 1),
    ),
    child: Row(
      children: [
        Icon(icon, color: on ? kPrimary : kMuted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(desc, style: const TextStyle(fontSize: 12, color: kMuted, height: 1.35)),
            ],
          ),
        ),
        Switch(value: on, onChanged: enabled && (on || !locked) ? onChanged : null),
      ],
    ),
  );
}

// ---------------------------------------------------------------------
// Phone number: type it, confirm it, verify it with an SMS code
// ---------------------------------------------------------------------

class PhoneSetupPage extends StatefulWidget {
  final String? initial;
  const PhoneSetupPage({super.key, this.initial});
  @override
  State<PhoneSetupPage> createState() => _PhoneSetupPageState();
}

class _PhoneSetupPageState extends State<PhoneSetupPage> {
  final _form = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.initial ?? '');
  final _shake = GlobalKey<ShakeState>();
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  String? _validate(String? v) {
    final base = vPhone(v);
    if (base != null) return context.tr('phone_invalid');
    return isE164(toE164(v!)) ? null : context.tr('phone_invalid');
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) {
      _shake.currentState?.shake();
      return;
    }
    final e164 = toE164(_phone.text);
    final ok = await confirmDialog(
      context,
      title: context.tr('mfa_phone_confirm_title'),
      icon: Icons.sms_outlined,
      confirm: context.tr('mfa_send_code'),
      cancel: context.tr('cancel'),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            e164,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('mfa_phone_help'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: kMuted, height: 1.4),
          ),
        ],
      ),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final c = await MfaService.startPhone(e164);
      if (!mounted) return;
      final done = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => MfaCodePage<bool>(
            challenge: c,
            onVerify: (c, code) async {
              await MfaService.confirmPhone(c, code, e164);
              return true;
            },
            onResend: MfaService.resend,
          ),
        ),
      );
      if (done == true && mounted) {
        await successDialog(
          context,
          title: context.tr('mfa_success'),
          message: context.tr('mfa_enabled_phone'),
          button: _doneLabel(context),
        );
        if (mounted) Navigator.of(context).pop(true);
      }
    } on AuthException catch (e) {
      if (mounted) {
        _shake.currentState?.shake();
        toast(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthShell(
    title: context.tr('mfa_phone_title'),
    subtitle: context.tr('mfa_phone_help'),
    back: true,
    child: Form(
      key: _form,
      child: Column(
        children: [
          UField(
            controller: _phone,
            hint: context.tr('mfa_phone_hint'),
            type: TextInputType.phone,
            maxLength: 20,
            action: TextInputAction.done,
            validator: _validate,
            onChanged: (_) => setState(() {}),
          ),
          // Live preview of the number exactly as it will be used.
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topLeft,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text(
                  isE164(toE164(_phone.text)) ? '→ ${toE164(_phone.text)}' : '',
                  style: const TextStyle(fontSize: 12, color: kMuted),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Shake(
            key: _shake,
            child: BusyButton(
              busy: _busy,
              label: context.tr('mfa_send_code'),
              onPressed: _send,
            ),
          ),
        ],
      ),
    ),
  );
}
