import 'package:equatable/equatable.dart';

import '../../domain/entities/time_entry.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/timesheet_dates.dart';
import '../../domain/usecases/timesheet_workflow.dart';
import '../../domain/weekly_reporting_lock.dart';

abstract class TimesheetState extends Equatable {
  const TimesheetState();

  @override
  List<Object?> get props => [];
}

class TimesheetInitial extends TimesheetState {
  const TimesheetInitial();
}

class TimesheetLoading extends TimesheetState {
  const TimesheetLoading();
}

class TimesheetReady extends TimesheetState {
  const TimesheetReady({
    required this.authUserId,
    required this.anchorDate,
    required this.viewMode,
    required this.weekEntries,
    this.projects = const [],
    this.weekSubmitted = false,
    this.periodLocked = false,
    this.canOverrideLock = false,
    this.unlockedDays = const {},
    this.runningTimer,
    this.timerElapsedSeconds = 0,
    this.actionError,
    this.actionMessage,
    this.busy = false,
  });

  final int authUserId;
  final DateTime anchorDate;
  final TimesheetViewMode viewMode;
  final List<TimeEntry> weekEntries;
  final List<TimesheetProjectOption> projects;
  final bool weekSubmitted;
  final bool periodLocked;
  final bool canOverrideLock;
  final Set<String> unlockedDays;
  final RunningTimer? runningTimer;
  final int timerElapsedSeconds;
  final String? actionError;
  final String? actionMessage;
  final bool busy;

  String get activeDayYmd => TimesheetDates.ymd(anchorDate);

  bool get editsBlocked =>
      periodLocked && !canOverrideLock && !unlockedDays.contains(activeDayYmd);

  List<TimeEntry> get dayEntries => weekEntries
      .where((e) => e.workDate == activeDayYmd)
      .toList(growable: false);

  int get dayTotalSeconds =>
      dayEntries.fold<int>(0, (sum, e) => sum + e.durationSeconds);

  int get weekTotalSeconds =>
      weekEntries.fold<int>(0, (sum, e) => sum + e.durationSeconds);

  List<TimesheetProjectOption> get activeProjects =>
      projects.where((p) => !p.isClosed).toList(growable: false);

  TimesheetReady copyWith({
    DateTime? anchorDate,
    TimesheetViewMode? viewMode,
    List<TimeEntry>? weekEntries,
    List<TimesheetProjectOption>? projects,
    bool? weekSubmitted,
    bool? periodLocked,
    bool? canOverrideLock,
    Set<String>? unlockedDays,
    RunningTimer? runningTimer,
    bool clearTimer = false,
    int? timerElapsedSeconds,
    String? actionError,
    bool clearError = false,
    String? actionMessage,
    bool clearMessage = false,
    bool? busy,
  }) {
    return TimesheetReady(
      authUserId: authUserId,
      anchorDate: anchorDate ?? this.anchorDate,
      viewMode: viewMode ?? this.viewMode,
      weekEntries: weekEntries ?? this.weekEntries,
      projects: projects ?? this.projects,
      weekSubmitted: weekSubmitted ?? this.weekSubmitted,
      periodLocked: periodLocked ?? this.periodLocked,
      canOverrideLock: canOverrideLock ?? this.canOverrideLock,
      unlockedDays: unlockedDays ?? this.unlockedDays,
      runningTimer: clearTimer ? null : (runningTimer ?? this.runningTimer),
      timerElapsedSeconds: timerElapsedSeconds ?? this.timerElapsedSeconds,
      actionError: clearError ? null : (actionError ?? this.actionError),
      actionMessage: clearMessage
          ? null
          : (actionMessage ?? this.actionMessage),
      busy: busy ?? this.busy,
    );
  }

  bool isDayClosed(String workDateYmd, [DateTime? now]) =>
      !unlockedDays.contains(workDateYmd) &&
      TimesheetWorkflow.isLocked(
        workDateYmd,
        now: now ?? DateTime.now().toUtc(),
        weekSubmitted:
            weekSubmitted &&
            TimesheetWorkflow.sameReportingWeek(activeDayYmd, workDateYmd),
      );

  static bool computePeriodLocked(String workDateYmd) =>
      WeeklyReportingLock.isWorkDateInClosedReportingPeriod(workDateYmd);

  @override
  List<Object?> get props => [
    authUserId,
    anchorDate,
    viewMode,
    weekEntries,
    projects,
    weekSubmitted,
    periodLocked,
    canOverrideLock,
    unlockedDays,
    runningTimer,
    timerElapsedSeconds,
    actionError,
    actionMessage,
    busy,
  ];
}

class TimesheetFailure extends TimesheetState {
  const TimesheetFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
