import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/time_entry.dart';

abstract class TimerLocalDataSource {
  Future<RunningTimer?> read(int authUserId);

  Future<void> write(int authUserId, RunningTimer timer);

  Future<void> clear(int authUserId);
}

class TimerLocalDataSourceImpl implements TimerLocalDataSource {
  TimerLocalDataSourceImpl({SharedPreferences? prefs}) : _prefs = prefs;

  SharedPreferences? _prefs;

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  String _key(int userId) => 'tt_timesheet_timer_v1:$userId';

  @override
  Future<RunningTimer?> read(int authUserId) async {
    final prefs = await _ensurePrefs();
    final raw = prefs.getString(_key(authUserId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final startedAt = DateTime.tryParse(map['startedAt'] as String? ?? '');
      final workDate = (map['workDate'] as String? ?? '').trim();
      final id = (map['entryId'] as String? ?? '').trim();
      if (startedAt == null || workDate.isEmpty || id.isEmpty) return null;
      return RunningTimer(
        draftOrEntryId: id,
        startedAt: startedAt.toLocal(),
        workDate: workDate.length >= 10 ? workDate.substring(0, 10) : workDate,
        baseDurationSeconds: (map['baseDurationSeconds'] as num?)?.toInt() ?? 0,
        projectId: map['projectId'] as String?,
        projectName: map['projectName'] as String?,
        taskId: map['taskId'] as String?,
        description: map['description'] as String?,
        isBillable: map['isBillable'] as bool? ?? true,
        isPaused: map['isPaused'] as bool? ?? false,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(int authUserId, RunningTimer timer) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(
      _key(authUserId),
      jsonEncode({
        'entryId': timer.draftOrEntryId,
        'startedAt': timer.startedAt.toUtc().toIso8601String(),
        'workDate': timer.workDate,
        'baseDurationSeconds': timer.baseDurationSeconds,
        'projectId': timer.projectId,
        'projectName': timer.projectName,
        'taskId': timer.taskId,
        'description': timer.description,
        'isBillable': timer.isBillable,
        'isPaused': timer.isPaused,
      }),
    );
  }

  @override
  Future<void> clear(int authUserId) async {
    final prefs = await _ensurePrefs();
    await prefs.remove(_key(authUserId));
  }
}
