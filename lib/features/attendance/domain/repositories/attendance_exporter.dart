import 'dart:typed_data';

import '../entities/attendance_row.dart';

typedef AttendanceFile = ({String name, Uint8List bytes});

abstract class AttendanceExporter {
  Future<AttendanceFile> period({
    required String dateFrom,
    required String dateTo,
    required List<AttendanceRow> rows,
  });

  Future<AttendanceFile> employee({
    required String name,
    required String dateFrom,
    required String dateTo,
    required List<AttendanceRow> rows,
  });
}
