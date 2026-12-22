import '../domain/entities/attendance_row.dart';
import '../domain/entities/attendance_status.dart';
import '../domain/entities/daily_attendance_report.dart';
import '../domain/entities/workday_settings.dart';

AttendanceReport parseDailyAttendanceReport(Map<String, dynamic> json) {
  final day = json['date'] as String? ?? '';
  return _report(json, dateFrom: day, dateTo: day);
}

AttendanceReport parsePeriodAttendanceReport(Map<String, dynamic> json) {
  final from = json['date_from'] as String? ?? '';
  final to = json['date_to'] as String? ?? from;
  return _report(json, dateFrom: from, dateTo: to);
}

AttendanceReport _report(
  Map<String, dynamic> json, {
  required String dateFrom,
  required String dateTo,
}) {
  final items = json['items'] as List<dynamic>? ?? const [];
  final workday = json['workday'];
  final wd = workday is Map ? workday : const {};
  return AttendanceReport(
    dateFrom: dateFrom,
    dateTo: dateTo,
    workdayStart: wd['workday_start'] as String?,
    lateThresholdMinutes: (wd['late_threshold_minutes'] as num?)?.toInt(),
    rows: items
        .whereType<Map>()
        .map(
          (e) => _mapItemToRow(
            item: Map<String, dynamic>.from(e),
            fallbackDay: dateFrom,
          ),
        )
        .toList(),
  );
}

List<AttendanceRecord> parseAttendanceRecords(dynamic raw) {
  if (raw is! List) return const [];
  final result = <AttendanceRecord>[];
  for (final cam in raw) {
    if (cam is! Map) continue;
    final cameraIp = (cam['camera_ip'] as String?) ?? '';
    final records = cam['records'];
    if (records is! List) continue;
    for (final r in records) {
      if (r is! Map) continue;
      final map = Map<String, dynamic>.from(r);
      result.add(
        AttendanceRecord(
          cameraIp: cameraIp,
          personId: (map['person_id'] as String?) ?? '',
          name: (map['name'] as String?) ?? '',
          department: (map['department'] as String?) ?? '',
          time: DateTime.tryParse((map['time'] as String?) ?? ''),
          checkpoint: (map['checkpoint'] as String?) ?? '',
        ),
      );
    }
  }
  return result;
}

WorkdaySettings parseWorkdaySettings(Map<String, dynamic> json) {
  String apiTimeToInput(String? t) {
    final raw = (t ?? '').trim();
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw);
    if (match == null) return '09:00';
    return '${match.group(1)!.padLeft(2, '0')}:${match.group(2)!}';
  }

  return WorkdaySettings(
    startTime: apiTimeToInput(json['workday_start'] as String?),
    endTime: apiTimeToInput(json['workday_end'] as String?),
    lateMinutes: json['late_threshold_minutes'] as int? ?? 15,
    dailyHours: (json['daily_hours_norm'] as num?)?.toDouble() ?? 8,
  );
}

Map<String, dynamic> workdaySettingsToJson(WorkdaySettings settings) {
  String inputTimeToApi(String t) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(t.trim());
    if (match == null) return '09:00:00';
    return '${match.group(1)!.padLeft(2, '0')}:${match.group(2)!}:00';
  }

  return {
    'workday_start': inputTimeToApi(settings.startTime),
    'workday_end': inputTimeToApi(settings.endTime),
    'late_threshold_minutes': settings.lateMinutes,
    'daily_hours_norm': settings.dailyHours,
  };
}

String? _text(Object? value) {
  final s = value is String ? value.trim() : null;
  return s == null || s.isEmpty ? null : s;
}

DateTime? _time(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

AttendanceRow _mapItemToRow({
  required Map<String, dynamic> item,
  required String fallbackDay,
}) {
  final appUserId = (item['app_user_id'] as num?)?.toInt();
  final isMapped = item['is_mapped'] as bool? ?? appUserId != null;
  final cameraNo = _text(item['camera_employee_no']);
  final day = _text(item['date']) ?? fallbackDay;
  final name = isMapped
      ? _text(item['display_name']) ?? _text(item['camera_name'])
      : _text(item['camera_name']) ?? _text(item['display_name']);
  final role = _text(item['role']);
  final position = _text(item['position']);

  return AttendanceRow(
    key: '$day|${appUserId ?? cameraNo ?? name}',
    date: day,
    name: name ?? (cameraNo != null ? 'Hikvision #$cameraNo' : '—'),
    department: position ?? _text(item['department']) ?? role ?? '',
    firstTime: _time(item['first_event_time']),
    lastTime: _time(item['last_event_time']),
    status: AttendanceStatus.fromApi(item['status'] as String?),
    email: _text(item['email']),
    role: role,
    position: position ?? _text(item['department']),
    appUserId: appUserId,
    cameraEmployeeNo: cameraNo,
    isMapped: isMapped,
    explanationText: _text(item['explanation_text']),
    explanationFileUrl: _text(item['explanation_file_url']),
  );
}
