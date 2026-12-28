import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/calendar_reminders.dart';

class ReminderMarksStore implements ReminderMarksRepository {
  ReminderMarksStore(this._prefs);

  static const _key = 'calendar_reminder_marks';

  final SharedPreferences _prefs;

  @override
  ReminderMarks? load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map || json['day'] is! String) return null;
      final dismissed = json['dismissed'];
      final snoozed = json['snoozed'];
      return ReminderMarks(
        day: json['day'] as String,
        dismissed: {if (dismissed is List) ...dismissed.whereType<String>()},
        snoozed: {
          if (snoozed is Map)
            for (final entry in snoozed.entries)
              if (entry.value is int)
                '${entry.key}': DateTime.fromMillisecondsSinceEpoch(
                  entry.value as int,
                ),
        },
      );
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(ReminderMarks marks) => _prefs.setString(
    _key,
    jsonEncode({
      'day': marks.day,
      'dismissed': marks.dismissed.toList(),
      'snoozed': {
        for (final entry in marks.snoozed.entries)
          entry.key: entry.value.millisecondsSinceEpoch,
      },
    }),
  );
}
