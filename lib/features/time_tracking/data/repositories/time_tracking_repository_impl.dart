import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/error/parallel.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../datasources/time_entries_remote_data_source.dart';
import '../datasources/timer_local_data_source.dart';

class TimeTrackingRepositoryImpl implements TimeTrackingRepository {
  TimeTrackingRepositoryImpl({
    required TimeEntriesRemoteDataSource remote,
    required TimerLocalDataSource timerLocal,
  }) : _remote = remote,
       _timerLocal = timerLocal;

  final TimeEntriesRemoteDataSource _remote;
  final TimerLocalDataSource _timerLocal;

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Right(await run());
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(userErrorText(e)));
    }
  }

  @override
  Future<Either<Failure, List<TimeEntry>>> listEntries({
    required int authUserId,
    required String from,
    required String to,
  }) {
    return _guard(() async {
      final rows = await _remote.listEntries(
        authUserId: authUserId,
        from: from,
        to: to,
      );
      return rows.map((e) => e.toEntity()).toList();
    });
  }

  @override
  Future<Either<Failure, TimeEntry>> createEntry({
    required int authUserId,
    required CreateTimeEntryParams params,
  }) {
    return _guard(() async {
      final row = await _remote.createEntry(
        authUserId: authUserId,
        params: params,
      );
      return row.toEntity();
    });
  }

  @override
  Future<Either<Failure, TimeEntry>> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  }) {
    return _guard(() async {
      final row = await _remote.patchEntry(
        authUserId: authUserId,
        params: params,
      );
      return row.toEntity();
    });
  }

  @override
  Future<Either<Failure, void>> deleteEntry({
    required int authUserId,
    required String entryId,
  }) {
    return _guard(() async {
      await _remote.deleteEntry(authUserId: authUserId, entryId: entryId);
    });
  }

  @override
  Future<Either<Failure, List<TimesheetProjectOption>>> loadTimesheetProjects({
    required int authUserId,
    bool includeClosed = true,
  }) {
    return _guard(() async {
      final (allowed, all) = await unwrapParallel(
        (
          _remote.fetchProjectAccessIds(authUserId),
          _remote.listProjectsForExpenses(includeArchived: includeClosed),
        ).wait,
      );
      final allowedSet = allowed.toSet();
      if (allowedSet.isEmpty) return <TimesheetProjectOption>[];
      return all.where((p) => allowedSet.contains(p.id)).toList();
    });
  }

  @override
  Future<Either<Failure, List<TtTask>>> listProjectTasks({
    required String clientId,
    required String projectId,
  }) {
    return _guard(
      () => _remote.listProjectTasks(clientId: clientId, projectId: projectId),
    );
  }

  @override
  Future<Either<Failure, WeeklySubmission>> submitWeekly({
    required int authUserId,
    String? workDate,
  }) {
    return _guard(
      () => _remote.submitWeekly(authUserId: authUserId, workDate: workDate),
    );
  }

  @override
  Future<Either<Failure, List<WeeklySubmission>>> listWeeklySubmissions({
    required int authUserId,
    String? from,
    String? to,
  }) {
    return _guard(
      () => _remote.listWeeklySubmissions(
        authUserId: authUserId,
        from: from,
        to: to,
      ),
    );
  }

  @override
  Future<Either<Failure, DateTime?>> grantEditUnlock({
    required int authUserId,
    required String workDate,
  }) {
    return _guard(
      () => _remote.grantEditUnlock(authUserId: authUserId, workDate: workDate),
    );
  }

  @override
  Future<RunningTimer?> readRunningTimer(int authUserId) {
    return _timerLocal.read(authUserId);
  }

  @override
  Future<void> saveRunningTimer(int authUserId, RunningTimer timer) {
    return _timerLocal.write(authUserId, timer);
  }

  @override
  Future<void> clearRunningTimer(int authUserId) {
    return _timerLocal.clear(authUserId);
  }
}
