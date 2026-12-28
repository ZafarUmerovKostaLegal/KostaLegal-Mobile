import 'dart:convert';

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/entities/attendance_marker.dart';
import '../domain/entities/attendance_status.dart';
import '../domain/entities/workday_settings.dart';
import '../domain/repositories/attendance_markers_repository.dart';
import 'attendance_parsers.dart';

const _report = '/api/v1/attendance/report';

class AttendanceMarkersRepositoryImpl implements AttendanceMarkersRepository {
  AttendanceMarkersRepositoryImpl({
    required ApiClient apiClient,
    this.snapshotPause = const Duration(seconds: 5),
  }) : _api = apiClient;

  final ApiClient _api;
  final Duration snapshotPause;

  Future<Object?> _json(
    String path,
    Map<String, String>? query,
    Duration timeout,
  ) async => jsonDecode(
    utf8.decode(
      (await _api.get(
        path,
        queryParameters: query,
        timeout: timeout,
      )).bodyBytes,
    ),
  );

  Future<({List<AttendanceMarker> markers, bool pending})> _range(
    Map<String, String> query,
  ) async => parseAttendanceMarkers(
    await _json('$_report/range', query, const Duration(seconds: 60)),
  );

  @override
  Future<List<AttendanceMarker>> markers({
    required String dateFrom,
    required String dateTo,
    int? userId,
  }) async {
    final query = {'date_from': dateFrom, 'date_to': dateTo};
    try {
      var report = await _range(query);
      if (report.pending) {
        await Future<void>.delayed(snapshotPause);
        report = await _range(query);
      }
      return [
        for (final marker in report.markers)
          if (userId == null || marker.userId == userId) marker,
      ];
    } on AuthException {
      rethrow;
    } catch (_) {
      return _fromPeriod(query, userId);
    }
  }

  Future<List<AttendanceMarker>> _fromPeriod(
    Map<String, String> query,
    int? userId,
  ) async {
    final raw = await _json('$_report/period', {
      ...query,
      if (userId != null) 'app_user_id': '$userId',
    }, const Duration(minutes: 3));
    final report = parsePeriodAttendanceReport(
      Map<String, dynamic>.from(raw! as Map),
    );
    return [
      for (final row in report.rows)
        if (row.appUserId case final id?
            when (userId == null || id == userId) &&
                (row.status == AttendanceStatus.late ||
                    row.status == AttendanceStatus.absent))
          AttendanceMarker(
            date: row.date,
            userId: id,
            late: row.status == AttendanceStatus.late,
            arrival: row.firstTime,
            explanation: row.explanationText,
          ),
    ];
  }

  @override
  Future<WorkdaySettings> workday() async {
    final raw = await _json(
      '/api/v1/attendance/settings/workday',
      null,
      const Duration(seconds: 30),
    );
    return parseWorkdaySettings(Map<String, dynamic>.from(raw! as Map));
  }
}
