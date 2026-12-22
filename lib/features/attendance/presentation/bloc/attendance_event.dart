import 'package:equatable/equatable.dart';

import '../../domain/entities/attendance_status.dart';
import '../../domain/entities/workday_settings.dart';
import 'attendance_state.dart';

abstract class AttendanceEvent extends Equatable {
  const AttendanceEvent();
  @override
  List<Object?> get props => [];
}

class AttendanceStarted extends AttendanceEvent {
  const AttendanceStarted();
}

class AttendanceRefreshed extends AttendanceEvent {
  const AttendanceRefreshed();
}

class AttendanceDaySelected extends AttendanceEvent {
  const AttendanceDaySelected(this.day);
  final String day;
  @override
  List<Object?> get props => [day];
}

class AttendanceWeekShifted extends AttendanceEvent {
  const AttendanceWeekShifted(this.delta);
  final int delta;
  @override
  List<Object?> get props => [delta];
}

class AttendancePeriodChanged extends AttendanceEvent {
  const AttendancePeriodChanged(this.from, this.to);
  final String from;
  final String to;
  @override
  List<Object?> get props => [from, to];
}

class AttendanceStatusFilterChanged extends AttendanceEvent {
  const AttendanceStatusFilterChanged(this.status);
  final AttendanceStatus? status;
  @override
  List<Object?> get props => [status];
}

class AttendanceEmployeesChanged extends AttendanceEvent {
  const AttendanceEmployeesChanged(this.keys);
  final Set<String> keys;
  @override
  List<Object?> get props => [keys];
}

class AttendanceViewChanged extends AttendanceEvent {
  const AttendanceViewChanged(this.view);
  final AttendanceView view;
  @override
  List<Object?> get props => [view];
}

class AttendanceEmployeeOpened extends AttendanceEvent {
  const AttendanceEmployeeOpened(this.key);
  final String key;
  @override
  List<Object?> get props => [key];
}

class AttendanceWorkdaySettingsSaved extends AttendanceEvent {
  const AttendanceWorkdaySettingsSaved(this.settings);
  final WorkdaySettings settings;
  @override
  List<Object?> get props => [settings];
}

class AttendanceExplanationUploadRequested extends AttendanceEvent {
  const AttendanceExplanationUploadRequested({
    required this.rowKey,
    required this.filePath,
    required this.fileName,
  });

  final String rowKey;
  final String filePath;
  final String fileName;

  @override
  List<Object?> get props => [rowKey, filePath, fileName];
}
