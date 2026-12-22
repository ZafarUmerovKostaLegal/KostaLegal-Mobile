import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'system_ui.dart';

class ThemeController extends ChangeNotifier {
  ThemeController(this._prefs);

  static const storageKey = 'appTheme';

  final SharedPreferences _prefs;
  ThemeMode _mode = ThemeMode.light;

  ThemeMode get mode => _mode;
  bool get isDark => _mode == ThemeMode.dark;

  Future<void> load() async {
    final stored = _prefs.getString(storageKey);
    if (stored == 'dark') {
      _mode = ThemeMode.dark;
    } else if (stored == 'light') {
      _mode = ThemeMode.light;
    }
    AppSystemUi.apply(_mode);
    notifyListeners();
  }

  Future<void> toggle() async {
    _mode = isDark ? ThemeMode.light : ThemeMode.dark;
    await _prefs.setString(storageKey, isDark ? 'dark' : 'light');
    AppSystemUi.apply(_mode);
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode != ThemeMode.light && mode != ThemeMode.dark) return;
    if (_mode == mode) return;
    _mode = mode;
    await _prefs.setString(storageKey, isDark ? 'dark' : 'light');
    AppSystemUi.apply(_mode);
    notifyListeners();
  }
}
