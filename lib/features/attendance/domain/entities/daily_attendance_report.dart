import 'package:equatable/equatable.dart';

import 'attendance_row.dart';

class AttendanceReport extends Equatable {
  const AttendanceReport({
    required this.dateFrom,
    required this.dateTo,
    required this.rows,
    this.workdayStart,
    this.lateThresholdMinutes,
  });

  final String dateFrom;
  final String dateTo;
  final List<AttendanceRow> rows;

  final String? workdayStart;
  final int? lateThresholdMinutes;

  @override
  List<Object?> get props => [
    dateFrom,
    dateTo,
    rows,
    workdayStart,
    lateThresholdMinutes,
  ];
}

class AttendanceRecord extends Equatable {
  const AttendanceRecord({
    required this.cameraIp,
    required this.personId,
    required this.name,
    required this.department,
    required this.time,
    required this.checkpoint,
    this.status = '',
  });

  final String cameraIp;
  final String personId;
  final String name;
  final String department;
  final DateTime? time;
  final String checkpoint;
  final String status;

  @override
  List<Object?> get props => [
    cameraIp,
    personId,
    name,
    department,
    time,
    checkpoint,
    status,
  ];
}
