import 'package:equatable/equatable.dart';

import 'attendance_status.dart';

class AttendanceRow extends Equatable {
  const AttendanceRow({
    required this.key,
    required this.date,
    required this.name,
    this.department = '',
    this.firstTime,
    this.lastTime,
    this.status,
    this.email,
    this.role,
    this.position,
    this.appUserId,
    this.cameraEmployeeNo,
    this.isMapped = true,
    this.explanationText,
    this.explanationFileUrl,
  });

  final String key;

  final String date;
  final String name;

  final String department;
  final DateTime? firstTime;
  final DateTime? lastTime;
  final AttendanceStatus? status;
  final String? email;
  final String? role;
  final String? position;
  final int? appUserId;
  final String? cameraEmployeeNo;
  final bool isMapped;
  final String? explanationText;
  final String? explanationFileUrl;

  bool get hasExplanation =>
      (explanationFileUrl ?? '').isNotEmpty ||
      (explanationText ?? '').trim().isNotEmpty;

  AttendanceRow copyWith({
    AttendanceStatus? status,
    DateTime? firstTime,
    DateTime? lastTime,
  }) {
    return AttendanceRow(
      key: key,
      date: date,
      name: name,
      department: department,
      firstTime: firstTime ?? this.firstTime,
      lastTime: lastTime ?? this.lastTime,
      status: status ?? this.status,
      email: email,
      role: role,
      position: position,
      appUserId: appUserId,
      cameraEmployeeNo: cameraEmployeeNo,
      isMapped: isMapped,
      explanationText: explanationText,
      explanationFileUrl: explanationFileUrl,
    );
  }

  @override
  List<Object?> get props => [
    key,
    date,
    name,
    department,
    firstTime,
    lastTime,
    status,
    email,
    role,
    position,
    appUserId,
    cameraEmployeeNo,
    isMapped,
    explanationText,
    explanationFileUrl,
  ];
}
