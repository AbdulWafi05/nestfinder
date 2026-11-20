import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';
import 'validators.dart' show passwordScore;

// =====================================================================
// Motion helpers. Everything uses implicit animations or one small
// controller, so it stays cheap on low-end phones and on web.
// =====================================================================

/// Page change for every screen: a short fade with a small slide up.
class SlideFadeTransitionsBuilder extends PageTransitionsBuilder {
  const SlideFadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    final leaving = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOut);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.06, 0),
          end: Offset.zero,
        ).animate(curved),
        // The page underneath drifts back a little while the new one arrives.
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset.zero,
            end: const Offset(-0.03, 0),
          ).animate(leaving),
          child: child,
        ),
      ),
    );
  }
}

/// Shakes its child sideways. Call `key.currentState?.shake()` on an error.
class Shake extends StatefulWidget {
  final Widget child;
  const Shake({super.key, required this.child});

  @override
  ShakeState createState() => ShakeState();
}

class ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  void shake() {
    if (mounted) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, child) {
      // Damped sine wave: 3 swings that fade out.
      final t = _c.value;
      final dx = math.sin(t * math.pi * 6) * 10 * (1 - t);
      return Transform.translate(offset: Offset(dx, 0), child: child);
    },
  );
}

/// Scales and fades in once, optionally after a delay.
class PopIn extends StatelessWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  const PopIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
  });

  @override
  Widget build(BuildContext context) {
    final total = delay + duration;
    final start = total.inMilliseconds == 0
        ? 0.0
        : delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutBack),
      builder: (_, v, w) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.6 + 0.4 * v, child: w),
      ),
      child: child,
    );
  }
}

/// Gentle up-and-down float, used on the icon at the top of auth screens.
class Floating extends StatefulWidget {
  final Widget child;
  final double distance;
  const Floating({super.key, required this.child, this.distance = 6});

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, child) => Transform.translate(
      offset: Offset(0, Curves.easeInOut.transform(_c.value) * -widget.distance),
      child: child,
    ),
  );
}

/// A circle that grows in and then draws a check mark.
class AnimatedCheck extends StatelessWidget {
  final double size;
  final Color? color;
  const AnimatedCheck({super.key, this.size = 72, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? kPrimary;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _CheckPainter(v, c)),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  final double t;
  final Color color;
  _CheckPainter(this.t, this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final circleT = Curves.easeOutBack.transform((t / 0.55).clamp(0.0, 1.0));
    final center = s.center(Offset.zero);
    canvas.drawCircle(
      center,
      s.width / 2 * circleT,
      Paint()..color = color.withAlpha(30),
    );
    canvas.drawCircle(
      center,
      s.width / 2 * circleT - 1.5,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final p1 = Offset(s.width * 0.28, s.height * 0.52);
    final p2 = Offset(s.width * 0.45, s.height * 0.68);
    final p3 = Offset(s.width * 0.74, s.height * 0.34);
    final k = ((t - 0.45) / 0.55).clamp(0.0, 1.0);
    if (k <= 0) return;
    final path = Path()..moveTo(p1.dx, p1.dy);
    final firstLen = (p2 - p1).distance, secondLen = (p3 - p2).distance;
    final drawn = k * (firstLen + secondLen);
    if (drawn <= firstLen) {
      final f = drawn / firstLen;
      path.lineTo(p1.dx + (p2.dx - p1.dx) * f, p1.dy + (p2.dy - p1.dy) * f);
    } else {
      final f = (drawn - firstLen) / secondLen;
      path
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p2.dx + (p3.dx - p2.dx) * f, p2.dy + (p3.dy - p2.dy) * f);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.color != color;
}

/// Four-segment password strength bar. Colour and fill animate as you type.
class StrengthMeter extends StatelessWidget {
  final String password;
  const StrengthMeter(this.password, {super.key});

  static const _labels = ['', 'Weak', 'Fair', 'Good', 'Strong'];
  static const _colors = [
    Colors.transparent,
    Color(0xFFDC2626),
    Color(0xFFD97706),
    Color(0xFF65A30D),
    Color(0xFF16A34A),
  ];

  @override
  Widget build(BuildContext context) {
    final score = passwordScore(password);
    final color = _colors[score];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 4; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOut,
                  height: 5,
                  margin: EdgeInsets.only(right: i < 4 ? 5 : 0),
                  decoration: BoxDecoration(
                    color: i <= score ? color : context.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Text(
            score == 0 ? ' ' : 'Password strength: ${_labels[score]}',
            key: ValueKey(score),
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ),
      ],
    );
  }
}

/// One line of the "Password must have" checklist; the icon pops when met.
class RequirementLine extends StatelessWidget {
  final bool ok;
  final String text;
  const RequirementLine(this.ok, this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (c, a) => ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
            child: c,
          ),
          child: Icon(
            ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
            key: ValueKey(ok),
            size: 18,
            color: ok ? const Color(0xFF16A34A) : kMuted,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 12,
              color: ok ? const Color(0xFF16A34A) : Theme.of(context).colorScheme.onSurface,
            ),
            child: Text(text),
          ),
        ),
      ],
    ),
  );
}

/// Shows a message with a smooth expand/collapse (inline form errors).
class AnimatedMessage extends StatelessWidget {
  final String? text;
  final Color color;
  const AnimatedMessage(this.text, {super.key, this.color = Colors.red});

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
    alignment: Alignment.topCenter,
    child: text == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              text!,
              textAlign: TextAlign.center,
              style: TextStyle(color: color, fontSize: 12),
            ),
          ),
  );
}
