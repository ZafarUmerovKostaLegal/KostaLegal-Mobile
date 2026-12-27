import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/time_entry.dart';
import '../entities/timesheet_project_option.dart';
import '../entities/tt_catalog.dart';

abstract class TimeTrackingRepository {
  Future<Either<Failure, List<TimeEntry>>> listEntries({
    required int authUserId,
    required String from,
    required String to,
  });

  Future<Either<Failure, TimeEntry>> createEntry({
    required int authUserId,
    required CreateTimeEntryParams params,
  });

  Future<Either<Failure, TimeEntry>> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  });

  Future<Either<Failure, void>> deleteEntry({
    required int authUserId,
    required String entryId,
  });

  Future<Either<Failure, List<TimesheetProjectOption>>> loadTimesheetProjects({
    required int authUserId,
    bool includeClosed = true,
  });

  Future<Either<Failure, List<TtTask>>> listProjectTasks({
    required String clientId,
    required String projectId,
  });

  Future<Either<Failure, WeeklySubmission>> submitWeekly({
    required int authUserId,
    String? workDate,
  });

  Future<Either<Failure, List<WeeklySubmission>>> listWeeklySubmissions({
    required int authUserId,
    String? from,
    String? to,
  });

  Future<Either<Failure, DateTime?>> grantEditUnlock({
    required int authUserId,
    required String workDate,
  });

  Future<RunningTimer?> readRunningTimer(int authUserId);

  Future<void> saveRunningTimer(int authUserId, RunningTimer timer);

  Future<void> clearRunningTimer(int authUserId);
}
