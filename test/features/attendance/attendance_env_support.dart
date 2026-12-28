import 'dart:typed_data';

import 'package:kosta_legal/features/attendance/domain/entities/attendance_marker.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_row.dart';
import 'package:kosta_legal/features/attendance/domain/entities/camera_data.dart';
import 'package:kosta_legal/features/attendance/domain/entities/workday_settings.dart';
import 'package:kosta_legal/features/attendance/domain/repositories/attendance_exporter.dart';
import 'package:kosta_legal/features/attendance/domain/repositories/attendance_markers_repository.dart';
import 'package:kosta_legal/features/attendance/domain/repositories/camera_repository.dart';

class FakeCameras implements CameraRepository {
  final calls = <String>[];
  CameraStatus value = CameraStatus(
    total: 12345,
    from: DateTime(2026, 1, 1),
    to: DateTime(2026, 1, 2),
    lastPoll: DateTime(2026, 1, 2, 9, 5),
  );
  CameraImport result = CameraImport(
    mapped: 4,
    stored: 4,
    from: DateTime(2025, 12, 1),
    to: DateTime(2025, 12, 31),
  );
  Object? failStatus;
  Object? failWrite;

  @override
  Future<CameraStatus> status() async {
    calls.add('status');
    if (failStatus != null) throw failStatus!;
    return value;
  }

  @override
  Future<void> reload({
    required String dateFrom,
    required String dateTo,
  }) async {
    if (failWrite != null) throw failWrite!;
    calls.add('reload:$dateFrom:$dateTo');
  }

  @override
  Future<CameraImport> importCsv({
    required String path,
    required String name,
  }) async {
    if (failWrite != null) throw failWrite!;
    calls.add('import:$name');
    return result;
  }
}

class FakeExporter implements AttendanceExporter {
  final calls = <String>[];
  Object? fail;

  @override
  Future<AttendanceFile> period({
    required String dateFrom,
    required String dateTo,
    required List<AttendanceRow> rows,
  }) async {
    if (fail != null) throw fail!;
    calls.add('period:$dateFrom:$dateTo:${rows.length}');
    return (name: 'period.xlsx', bytes: Uint8List(1));
  }

  @override
  Future<AttendanceFile> employee({
    required String name,
    required String dateFrom,
    required String dateTo,
    required List<AttendanceRow> rows,
  }) async {
    calls.add('employee:$name:$dateFrom:$dateTo:${rows.length}');
    return (name: 'employee.xlsx', bytes: Uint8List(1));
  }
}

class FakeMarkers implements AttendanceMarkersRepository {
  final calls = <String>[];
  List<AttendanceMarker> list = const [];
  WorkdaySettings settings = const WorkdaySettings(
    startTime: '09:00',
    endTime: '18:00',
    lateMinutes: 15,
    dailyHours: 8,
  );
  Object? fail;
  Object? failWorkday;

  @override
  Future<List<AttendanceMarker>> markers({
    required String dateFrom,
    required String dateTo,
    int? userId,
  }) async {
    calls.add('$dateFrom:$dateTo:$userId');
    if (fail != null) throw fail!;
    return list;
  }

  @override
  Future<WorkdaySettings> workday() async {
    if (failWorkday != null) throw failWorkday!;
    return settings;
  }
}
