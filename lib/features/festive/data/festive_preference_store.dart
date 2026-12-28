import 'package:shared_preferences/shared_preferences.dart';

import '../domain/festive_rules.dart';

class FestivePreferenceStore implements FestivePreference {
  FestivePreferenceStore(this._prefs);

  static const _key = 'snowfall_disabled';

  final SharedPreferences _prefs;

  @override
  bool get enabled => _prefs.getBool(_key) != true;

  @override
  Future<void> setEnabled(bool enabled) => _prefs.setBool(_key, !enabled);
}
