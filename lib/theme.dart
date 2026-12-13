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
  colors: [Color(0xFF0B1B52), Color(0xFF1E3FAE), Color(0xFF3A63E6)],
  stops: [0, 0.6, 1],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);
// Soft two-layer shadow: a wide faint glow plus a tight contact shadow.
const kShadow = [
  BoxShadow(color: Color(0x141E1B3A), blurRadius: 24, offset: Offset(0, 10)),
  BoxShadow(color: Color(0x0F1E1B3A), blurRadius: 4, offset: Offset(0, 1)),
];
const kRadius = 16.0; // cards, sheets, dialogs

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
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  final fill = dark ? const Color(0xFF1C2030) : kSurface;
  OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: c == Colors.transparent ? BorderSide.none : BorderSide(color: c, width: w),
  );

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
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        color: ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: cardBg,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kRadius),
        side: dark ? BorderSide(color: line) : BorderSide.none,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? const Color(0xFF2A3050) : const Color(0xFF1F2437),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: fill,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: TextStyle(color: ink, fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: link),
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
        minimumSize: const Size.fromHeight(52),
        elevation: 0,
        shape: shape,
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: line),
        shape: shape,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: link,
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: fill,
      hintStyle: TextStyle(
        color: dark ? const Color(0xFF6B7185) : const Color(0xFFA3A8B5),
        fontSize: 13.5,
      ),
      labelStyle: const TextStyle(fontSize: 13.5, color: kMuted),
      floatingLabelStyle: TextStyle(
        fontSize: 13,
        color: link,
        fontWeight: FontWeight.w600,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: field(Colors.transparent),
      enabledBorder: field(Colors.transparent),
      disabledBorder: field(Colors.transparent),
      focusedBorder: field(link, 1.6),
      errorBorder: field(Colors.red.shade400),
      focusedErrorBorder: field(Colors.red.shade400, 1.6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardBg,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shadowColor: const Color(0x331E1B3A),
      height: 68,
      indicatorColor: link.withAlpha(36),
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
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
