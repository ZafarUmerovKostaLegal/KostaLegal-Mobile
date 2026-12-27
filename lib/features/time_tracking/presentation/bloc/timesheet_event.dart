import 'package:equatable/equatable.dart';

import '../../domain/timesheet_dates.dart';

abstract class TimesheetEvent extends Equatable {
  const TimesheetEvent();

  @override
  List<Object?> get props => [];
}

class TimesheetStarted extends TimesheetEvent {
  const TimesheetStarted(this.authUserId, {this.canOverrideLock});

  final int authUserId;
  final bool? canOverrideLock;

  @override
  List<Object?> get props => [authUserId, canOverrideLock];
}

class TimesheetRefreshed extends TimesheetEvent {
  const TimesheetRefreshed({this.onComplete});

  final void Function()? onComplete;
}

class TimesheetViewModeChanged extends TimesheetEvent {
  const TimesheetViewModeChanged(this.mode);

  final TimesheetViewMode mode;

  @override
  List<Object?> get props => [mode];
}

class TimesheetDateShifted extends TimesheetEvent {
  const TimesheetDateShifted(this.deltaDays);

  final int deltaDays;

  @override
  List<Object?> get props => [deltaDays];
}

class TimesheetDateSelected extends TimesheetEvent {
  const TimesheetDateSelected(this.date, {this.viewMode});

  final DateTime date;
  final TimesheetViewMode? viewMode;

  @override
  List<Object?> get props => [date, viewMode];
}

class TimesheetEntryAdded extends TimesheetEvent {
  const TimesheetEntryAdded({
    required this.durationSeconds,
    required this.description,
    required this.isBillable,
    this.workDate,
    this.projectId,
    this.taskId,
  });

  final int durationSeconds;
  final String description;
  final bool isBillable;
  final String? workDate;
  final String? projectId;
  final String? taskId;

  @override
  List<Object?> get props => [
    durationSeconds,
    description,
    isBillable,
    workDate,
    projectId,
    taskId,
  ];
}

class TimesheetEntryUpdated extends TimesheetEvent {
  const TimesheetEntryUpdated({
    required this.entryId,
    required this.durationSeconds,
    required this.description,
    required this.isBillable,
    this.workDate,
    this.projectId,
    this.taskId,
  });

  final String entryId;
  final int durationSeconds;
  final String description;
  final bool isBillable;
  final String? workDate;
  final String? projectId;
  final String? taskId;

  @override
  List<Object?> get props => [
    entryId,
    durationSeconds,
    description,
    isBillable,
    workDate,
    projectId,
    taskId,
  ];
}

class TimesheetEntryDeleted extends TimesheetEvent {
  const TimesheetEntryDeleted(this.entryId);

  final String entryId;

  @override
  List<Object?> get props => [entryId];
}

class TimesheetWeekSubmitted extends TimesheetEvent {
  const TimesheetWeekSubmitted();
}

class TimesheetDayUnlocked extends TimesheetEvent {
  const TimesheetDayUnlocked(this.workDate);

  final String workDate;

  @override
  List<Object?> get props => [workDate];
}

class TimesheetTimerStarted extends TimesheetEvent {
  const TimesheetTimerStarted({
    this.description,
    this.isBillable = true,
    this.projectId,
    this.projectName,
    this.taskId,
    this.workDate,
  });

  final String? description;
  final bool isBillable;
  final String? projectId;
  final String? projectName;
  final String? taskId;
  final String? workDate;

  @override
  List<Object?> get props => [
    description,
    isBillable,
    projectId,
    projectName,
    taskId,
    workDate,
  ];
}

class TimesheetTimerStopped extends TimesheetEvent {
  const TimesheetTimerStopped();
}

class TimesheetTimerTicked extends TimesheetEvent {
  const TimesheetTimerTicked();
}

class TimesheetExternalTimerChanged extends TimesheetEvent {
  const TimesheetExternalTimerChanged();
}
