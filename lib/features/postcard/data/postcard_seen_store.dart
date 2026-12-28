import 'package:shared_preferences/shared_preferences.dart';

import '../domain/firm_postcard.dart';

class PostcardSeenStore implements PostcardSeenRepository {
  PostcardSeenStore(this._prefs);

  static const _prefix = 'firm_anniversary_seen_';

  final SharedPreferences _prefs;

  String _key(String email) => '$_prefix${email.trim().toLowerCase()}';

  @override
  int? seenYear(String email) => _prefs.getInt(_key(email));

  @override
  Future<void> markSeen(String email, int year) =>
      _prefs.setInt(_key(email), year);
}
