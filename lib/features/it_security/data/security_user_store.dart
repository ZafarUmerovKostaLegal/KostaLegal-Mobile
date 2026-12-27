import 'package:shared_preferences/shared_preferences.dart';

import '../domain/security_repository.dart';

class SecurityUserPrefs implements SecurityUserStore {
  const SecurityUserPrefs(this._prefs);

  static const _key = 'it_security_user_v1';

  final SharedPreferences _prefs;

  @override
  String? read() => _prefs.getString(_key);

  @override
  Future<void> write(String? userId) =>
      userId == null ? _prefs.remove(_key) : _prefs.setString(_key, userId);
}
