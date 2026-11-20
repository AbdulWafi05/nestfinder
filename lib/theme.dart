import 'package:flutter/cupertino.dart';

import 'package:flutter/material.dart';

import 'motion.dart';

const kPrimary = Color(0xFF1E3FAE);
const kAccent = Color(0xFFFF7A59);
const kBg = Colors.white;
const kInk = Color(0xFF222222);
const kMuted = Color(0xFF8A8F9C);
const kLine = Color(0xFFD9DCE3);
const kSurface = Color(0xFFF4F6FB);
const kGradient = LinearGradient(
  colors: [Color(0xFF0B1B52), Color(0xFF1E3FAE)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
const kShadow = [
  BoxShadow(color: Color(0x1A1E1B3A), blurRadius: 16, offset: Offset(0, 6)),
];

// No fixed colour on purpose: text takes the light or dark theme colour.
const kHead = TextStyle(fontSize: 22, fontWeight: FontWeight.w700);
const kSub = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

/// Colours that change between light and dark mode.
extension Pal on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get card => isDark ? const Color(0xFF1C2030) : Colors.white;
  Color get soft => isDark ? const Color(0xFF242A3D) : kSurface;
  Color get line => isDark ? const Color(0xFF3A4055) : kLine;
  Color get accent => Theme.of(this).colorScheme.primary;
}

ThemeData buildTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? const Color(0xFF12141C) : Colors.white;
  final cardBg = dark ? const Color(0xFF1C2030) : Colors.white;
  final ink = dark ? const Color(0xFFEDEFF5) : kInk;
  final line = dark ? const Color(0xFF3A4055) : kLine;
  final link = dark ? const Color(0xFF8FA6FF) : kPrimary;
  final button = dark ? const Color(0xFF3556D8) : kPrimary;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));

  final scheme = ColorScheme.fromSeed(
    seedColor: kPrimary,
    brightness: brightness,
  ).copyWith(primary: link, onSurface: ink, surface: bg);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    // Smooth fade + slide for screen changes (Android, web, desktop).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SlideFadeTransitionsBuilder(),
        // iOS and macOS keep the native swipe-back transition.
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: SlideFadeTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: SlideFadeTransitionsBuilder(),
        TargetPlatform.fuchsia: SlideFadeTransitionsBuilder(),
      },
    ),
    dividerTheme: DividerThemeData(color: line),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: button,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(46),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size.fromHeight(46),
        side: BorderSide(color: line),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: link,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: TextStyle(
        color: dark ? const Color(0xFF6B7185) : const Color(0xFFB9BDC7),
        fontSize: 13,
      ),
      labelStyle: const TextStyle(fontSize: 13, color: kMuted),
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: line)),
      disabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: line)),
      focusedBorder: UnderlineInputBorder(
        borderSide: BorderSide(color: link, width: 1.5),
      ),
      errorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.red, width: 1.5),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardBg,
      indicatorColor: link.withAlpha(40),
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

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
    builder:
        (_, v, w) => Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, 28 * (1 - v)), child: w),
        ),
    child: child,
  );
}
