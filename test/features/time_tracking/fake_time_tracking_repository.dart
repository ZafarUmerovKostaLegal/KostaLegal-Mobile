import 'package:dartz/dartz.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_catalog.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/time_tracking_repository.dart';

typedef DateRequest = ({int userId, String? from, String? to});

class FakeTimeTrackingRepository implements TimeTrackingRepository {
  final entryRequests = <DateRequest>[];
  final reportingRequests = <DateRequest>[];
  final submits = <({int userId, String? workDate})>[];
  final creates = <CreateTimeEntryParams>[];
  final updates = <PatchTimeEntryParams>[];
  final deletes = <String>[];
  List<TimeEntry> entries = [];
  Failure? entryLoadFailure;
  Failure? weeklyLoadFailure;
  Failure? submissionFailure;
  Failure? saveFailure;
  RunningTimer? timer;
  bool submitted = false;
  Future<void> Function(DateRequest)? beforeListEntries;

  static const submission = WeeklySubmission(
    authUserId: 7,
    weekStart: '2024-02-24',
    weekEnd: '2024-03-01',
    status: 'submitted',
  );

  @override
  Future<Either<Failure, List<TimeEntry>>> listEntries({
    required int authUserId,
    required String from,
    required String to,
  }) async {
    final request = (userId: authUserId, from: from, to: to);
    entryRequests.add(request);
    await beforeListEntries?.call(request);
    final failure = entryLoadFailure;
    return failure == null
        ? Right(
            List.of(
              entries.where(
                (e) =>
                    e.workDate.compareTo(from) >= 0 &&
                    e.workDate.compareTo(to) <= 0,
              ),
            ),
          )
        : Left(failure);
  }

  @override
  Future<Either<Failure, TimeEntry>> createEntry({
    required int authUserId,
    required CreateTimeEntryParams params,
  }) async {
    creates.add(params);
    if (saveFailure case final failure?) return Left(failure);
    final entry = TimeEntry(
      id: 'created',
      authUserId: authUserId,
      workDate: params.workDate,
      durationSeconds: params.durationSeconds,
      isBillable: params.isBillable,
      description: params.description,
      projectId: params.projectId,
      taskId: params.taskId,
    );
    entries.add(entry);
    return Right(entry);
  }

  @override
  Future<Either<Failure, TimeEntry>> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  }) async {
    updates.add(params);
    if (saveFailure case final failure?) return Left(failure);
    final index = entries.indexWhere((e) => e.id == params.entryId);
    final old = entries[index];
    final updated = TimeEntry(
      id: old.id,
      authUserId: authUserId,
      workDate: params.workDate ?? old.workDate,
      durationSeconds: params.durationSeconds ?? old.durationSeconds,
      isBillable: params.isBillable ?? old.isBillable,
      description: params.description,
      projectId: params.projectId,
      taskId: params.taskId,
    );
    entries[index] = updated;
    return Right(updated);
  }

  @override
  Future<Either<Failure, void>> deleteEntry({
    required int authUserId,
    required String entryId,
  }) async {
    deletes.add(entryId);
    entries.removeWhere((e) => e.id == entryId);
    return const Right(null);
  }

  @override
  Future<Either<Failure, List<TimesheetProjectOption>>> loadTimesheetProjects({
    required int authUserId,
    bool includeClosed = true,
  }) async => Right(projects);

  List<TimesheetProjectOption> projects = const [];

  @override
  Future<Either<Failure, List<TtTask>>> listProjectTasks({
    required String clientId,
    required String projectId,
  }) async => const Right([]);

  @override
  Future<Either<Failure, WeeklySubmission>> submitWeekly({
    required int authUserId,
    String? workDate,
  }) async {
    submits.add((userId: authUserId, workDate: workDate));
    if (submissionFailure case final failure?) return Left(failure);
    submitted = true;
    return const Right(submission);
  }

  @override
  Future<Either<Failure, List<WeeklySubmission>>> listWeeklySubmissions({
    required int authUserId,
    String? from,
    String? to,
  }) async {
    reportingRequests.add((userId: authUserId, from: from, to: to));
    if (weeklyLoadFailure case final failure?) return Left(failure);
    return Right(submitted ? [submission] : []);
  }

  @override
  Future<RunningTimer?> readRunningTimer(int authUserId) async => timer;

  @override
  Future<void> saveRunningTimer(int authUserId, RunningTimer timer) async {
    this.timer = timer;
  }

  @override
  Future<void> clearRunningTimer(int authUserId) async {
    timer = null;
  }

  @override
  Future<Either<Failure, DateTime?>> grantEditUnlock({
    required int authUserId,
    required String workDate,
  }) async => const Right(null);
}
