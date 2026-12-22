import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/time_entry.dart';
import '../entities/timesheet_project_option.dart';
import '../entities/tt_catalog.dart';
import '../repositories/time_tracking_repository.dart';
import '../timesheet_dates.dart';
import '../weekly_reporting_lock.dart';
import 'time_tracking_usecases.dart';

class TimesheetWorkflow {
  const TimesheetWorkflow(this._repository, this._loadEntries);

  final TimeTrackingRepository _repository;
  final LoadTimesheetEntries _loadEntries;

  Future<Either<Failure, TimesheetPeriod>> load(
    TimesheetLoadParams params, {
    required DateTime now,
    bool? lastKnownSubmission,
    bool justSubmitted = false,
  }) async {
    final workDate = TimesheetDates.ymd(params.anchorDate);
    final bounds = WeeklyReportingLock.reportingWeekBounds(workDate);
    final (entries, status) = await (
      _loadEntries(params),
      _repository.listWeeklySubmissions(
        authUserId: params.authUserId,
        from: bounds.weekStart,
        to: bounds.weekEnd,
      ),
    ).wait;
    return entries.fold(Left.new, (list) {
      final submitted =
          justSubmitted ||
          status.fold(
            (_) => lastKnownSubmission ?? false,
            (list) => list.any((submission) => submission.isSubmitted),
          );
      return Right(
        TimesheetPeriod(
          entries: list,
          weekSubmitted: submitted,
          periodLocked: isLocked(workDate, now: now, weekSubmitted: submitted),
          statusFailure: status.fold((failure) => failure, (_) => null),
        ),
      );
    });
  }

  static bool isLocked(
    String workDate, {
    required DateTime now,
    bool weekSubmitted = false,
  }) =>
      WeeklyReportingLock.isWorkDateInClosedReportingPeriod(workDate, now) ||
      (weekSubmitted &&
          !WeeklyReportingLock.isWorkDateInCurrentReportingWeek(workDate, now));

  static bool sameReportingWeek(String left, String right) =>
      WeeklyReportingLock.saturdayStartOfReportingWeek(left) ==
      WeeklyReportingLock.saturdayStartOfReportingWeek(right);

  Future<Either<Failure, List<TimesheetProjectOption>>> loadProjects(
    int userId,
  ) => _repository.loadTimesheetProjects(
    authUserId: userId,
    includeClosed: true,
  );

  Future<Either<Failure, List<TtTask>>> listTasks({
    required String clientId,
    required String projectId,
  }) => _repository.listProjectTasks(clientId: clientId, projectId: projectId);

  Future<Either<Failure, WeeklySubmission>> submitWeek(
    int userId,
    String workDate,
  ) => _repository.submitWeekly(authUserId: userId, workDate: workDate);

  Future<RunningTimer?> restoreTimer(int userId) =>
      _repository.readRunningTimer(userId);

  Future<void> startTimer(int userId, RunningTimer timer) =>
      _repository.saveRunningTimer(userId, timer);
}

class TimesheetPeriod {
  const TimesheetPeriod({
    required this.entries,
    required this.weekSubmitted,
    required this.periodLocked,
    this.statusFailure,
  });

  final List<TimeEntry> entries;
  final bool weekSubmitted;
  final bool periodLocked;
  final Failure? statusFailure;
}
