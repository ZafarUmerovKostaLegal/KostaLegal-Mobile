import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLocaleController extends ChangeNotifier {
  AppLocaleController(this._prefs);

  static const storageKey = 'app_locale_v1';
  static const supported = [Locale('ru'), Locale('en')];

  final SharedPreferences _prefs;
  Locale _locale = const Locale('ru');

  Locale get locale => _locale;
  bool get isEnglish => _locale.languageCode == 'en';

  Future<void> load() async {
    final stored = _prefs.getString(storageKey);
    if (stored == 'en' || stored == 'ru') {
      _locale = Locale(stored!);
      notifyListeners();
    }
  }

  Future<void> setLocale(Locale value) async {
    final code = value.languageCode;
    if (code != 'ru' && code != 'en') return;
    if (_locale.languageCode == code) return;
    _locale = Locale(code);
    await _prefs.setString(storageKey, code);
    notifyListeners();
  }
}
