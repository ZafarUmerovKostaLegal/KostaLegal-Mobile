import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/tt_report_filters.dart';
import '../../domain/repositories/tt_report_prefs.dart';

class TtReportPrefsStore implements TtReportPrefs {
  const TtReportPrefsStore(this._prefs);

  static const _key = 'tt_report_filters_v1';

  final SharedPreferences _prefs;

  @override
  TtReportFilters? read(DateTime today) {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map
          ? TtReportFilters.fromJson(
              Map<String, Object?>.from(decoded),
              today: today,
            )
          : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(TtReportFilters filters) async {
    await _prefs.setString(_key, jsonEncode(filters.toJson()));
  }
}
