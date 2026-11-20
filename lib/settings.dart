import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Theme and language, remembered on this device.
class AppSettings extends ChangeNotifier {
  ThemeMode _mode = ThemeMode.light;
  String _lang = 'en';

  ThemeMode get mode => _mode;
  String get lang => _lang;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _mode = p.getString('theme') == 'dark' ? ThemeMode.dark : ThemeMode.light;
      _lang = p.getString('lang') == 'ms' ? 'ms' : 'en';
    } catch (_) {
      // Storage unavailable: keep the defaults.
    }
  }

  Future<void> setMode(ThemeMode m) async {
    _mode = m;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('theme', m == ThemeMode.dark ? 'dark' : 'light');
    } catch (_) {}
  }

  Future<void> setLang(String l) async {
    _lang = l == 'ms' ? 'ms' : 'en';
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('lang', _lang);
    } catch (_) {}
  }
}

final AppSettings settings = AppSettings();

/// Put above the Navigator so every screen rebuilds when the language changes.
class AppScope extends InheritedNotifier<AppSettings> {
  const AppScope({
    super.key,
    required AppSettings super.notifier,
    required super.child,
  });
}
