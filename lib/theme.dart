import 'package:flutter/material.dart';

const kPrimary = Color(0xFF5B4BDB);
const kAccent = Color(0xFFFF7A59);
const kBg = Color(0xFFF5F6FB);
const kInk = Color(0xFF1E1B3A);
const kGradient = LinearGradient(
  colors: [Color(0xFF5B4BDB), Color(0xFF8E7CFF)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const kShadow = [BoxShadow(color: Color(0x1A1E1B3A), blurRadius: 20, offset: Offset(0, 8))];
const kHead = TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: kInk);
const kSub = TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: kInk);

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: kPrimary, secondary: kAccent),
      scaffoldBackgroundColor: kBg,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );

/// Fades and slides a widget up when it first appears. Higher [index] = later start.
class FadeSlide extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeSlide({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 450 + index * 90),
        curve: Curves.easeOutCubic,
        builder: (_, v, w) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 28 * (1 - v)), child: w),
        ),
        child: child,
      );
}
