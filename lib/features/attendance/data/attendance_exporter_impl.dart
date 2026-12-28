import 'dart:isolate';

import '../domain/entities/attendance_row.dart';
import '../domain/entities/daily_attendance_report.dart';
import '../domain/repositories/attendance_exporter.dart';
import '../domain/utils/attendance_logic.dart';
import 'attendance_remote_data_source.dart';
import 'export/attendance_xlsx.dart';

class AttendanceExporterImpl implements AttendanceExporter {
  AttendanceExporterImpl({
    required AttendanceRemoteDataSource remote,
    DateTime Function()? clock,
  }) : _remote = remote,
       _clock = clock ?? DateTime.now;

  final AttendanceRemoteDataSource _remote;
  final DateTime Function() _clock;

  String _name(String subject, String from, String to) {
    final safe = subject.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    final short = safe.length > 60 ? safe.substring(0, 60) : safe;
    return '${short}_${from}_$to.xlsx';
  }

  @override
  Future<AttendanceFile> period({
    required String dateFrom,
    required String dateTo,
    required List<AttendanceRow> rows,
  }) async {
    final now = _clock();
    return (
      name: _name('Посещаемость', dateFrom, dateTo),
      bytes: await Isolate.run(
        () => buildAttendancePeriodXlsx(
          dateFrom: dateFrom,
          dateTo: dateTo,
          rows: rows,
          now: now,
        ),
      ),
    );
  }

  @override
  Future<AttendanceFile> employee({
    required String name,
    required String dateFrom,
    required String dateTo,
    required List<AttendanceRow> rows,
  }) async {
    final today = toYmd(_clock());
    final end = dateTo.compareTo(today) > 0 ? today : dateTo;
    final camera = rows
        .map((row) => row.cameraEmployeeNo ?? '')
        .where((no) => no.isNotEmpty)
        .firstOrNull;
    List<AttendanceRecord>? marks;
    if (camera != null) {
      try {
        marks = await _remote.fetchRangeRecords(
          dateFrom: dateFrom,
          dateTo: end,
          personId: camera,
        );
      } catch (_) {}
    }
    return (
      name: _name('Посещаемость_$name', dateFrom, dateTo),
      bytes: await Isolate.run(
        () => buildAttendanceEmployeeXlsx(
          name: name,
          dateFrom: dateFrom,
          dateTo: end,
          rows: rows,
          marks: marks,
        ),
      ),
    );
  }
}
