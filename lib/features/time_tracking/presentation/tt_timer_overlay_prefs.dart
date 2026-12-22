import 'package:shared_preferences/shared_preferences.dart';

class TtTimerOverlayPrefs {
  TtTimerOverlayPrefs(this._prefs);

  final SharedPreferences _prefs;

  static const _dxKey = 'tt_timer_overlay_dx';
  static const _dyKey = 'tt_timer_overlay_dy';
  static const _collapsedKey = 'tt_timer_overlay_collapsed';

  double get dx => (_prefs.getDouble(_dxKey) ?? 0.5).clamp(0.0, 1.0);
  double get dy => (_prefs.getDouble(_dyKey) ?? 0.0).clamp(0.0, 1.0);
  bool get collapsed => _prefs.getBool(_collapsedKey) ?? false;

  Future<void> save({double? dx, double? dy, bool? collapsed}) async {
    if (dx != null) await _prefs.setDouble(_dxKey, dx.clamp(0.0, 1.0));
    if (dy != null) await _prefs.setDouble(_dyKey, dy.clamp(0.0, 1.0));
    if (collapsed != null) await _prefs.setBool(_collapsedKey, collapsed);
  }
}
