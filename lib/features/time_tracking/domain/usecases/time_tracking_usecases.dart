import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../entities/time_entry.dart';
import '../repositories/time_tracking_repository.dart';
import '../timesheet_dates.dart';

class LoadTimesheetEntries
    extends UseCase<List<TimeEntry>, TimesheetLoadParams> {
  LoadTimesheetEntries(this._repository);

  final TimeTrackingRepository _repository;

  @override
  Future<Either<Failure, List<TimeEntry>>> call(TimesheetLoadParams params) {
    late final String from;
    late final String to;
    if (params.viewMode == TimesheetViewMode.calendar) {
      final monthStart = DateTime(
        params.anchorDate.year,
        params.anchorDate.month,
        1,
      );
      final monthEnd = DateTime(
        params.anchorDate.year,
        params.anchorDate.month + 1,
        0,
      );
      from = TimesheetDates.ymd(monthStart);
      to = TimesheetDates.ymd(monthEnd);
    } else {
      final weekStart = TimesheetDates.startOfWeek(params.anchorDate);
      from = TimesheetDates.ymd(weekStart);
      to = TimesheetDates.ymd(TimesheetDates.endOfWeek(params.anchorDate));
    }
    return _repository.listEntries(
      authUserId: params.authUserId,
      from: from,
      to: to,
    );
  }
}

class CreateTimeEntryArgs extends Equatable {
  const CreateTimeEntryArgs({required this.authUserId, required this.body});

  final int authUserId;
  final CreateTimeEntryParams body;

  @override
  List<Object?> get props => [authUserId, body];
}

class CreateTimeEntry extends UseCase<TimeEntry, CreateTimeEntryArgs> {
  CreateTimeEntry(this._repository);

  final TimeTrackingRepository _repository;

  @override
  Future<Either<Failure, TimeEntry>> call(CreateTimeEntryArgs params) {
    return _repository.createEntry(
      authUserId: params.authUserId,
      params: params.body,
    );
  }
}

class PatchTimeEntryArgs extends Equatable {
  const PatchTimeEntryArgs({required this.authUserId, required this.body});

  final int authUserId;
  final PatchTimeEntryParams body;

  @override
  List<Object?> get props => [authUserId, body];
}

class PatchTimeEntry extends UseCase<TimeEntry, PatchTimeEntryArgs> {
  PatchTimeEntry(this._repository);

  final TimeTrackingRepository _repository;

  @override
  Future<Either<Failure, TimeEntry>> call(PatchTimeEntryArgs params) {
    return _repository.patchEntry(
      authUserId: params.authUserId,
      params: params.body,
    );
  }
}

class DeleteTimeEntryArgs extends Equatable {
  const DeleteTimeEntryArgs({required this.authUserId, required this.entryId});

  final int authUserId;
  final String entryId;

  @override
  List<Object?> get props => [authUserId, entryId];
}

class DeleteTimeEntry extends UseCase<void, DeleteTimeEntryArgs> {
  DeleteTimeEntry(this._repository);

  final TimeTrackingRepository _repository;

  @override
  Future<Either<Failure, void>> call(DeleteTimeEntryArgs params) {
    return _repository.deleteEntry(
      authUserId: params.authUserId,
      entryId: params.entryId,
    );
  }
}

class PersistTimerStopParams extends Equatable {
  const PersistTimerStopParams({
    required this.authUserId,
    required this.timer,
    required this.stoppedAt,
  });

  final int authUserId;
  final RunningTimer timer;
  final DateTime stoppedAt;

  @override
  List<Object?> get props => [authUserId, timer, stoppedAt];
}

class PersistTimerStop extends UseCase<TimeEntry?, PersistTimerStopParams> {
  PersistTimerStop(this._repository);

  final TimeTrackingRepository _repository;

  static const minEntrySeconds = 60;

  @override
  Future<Either<Failure, TimeEntry?>> call(
    PersistTimerStopParams params,
  ) async {
    final total = params.timer.elapsedSeconds(params.stoppedAt);
    if (total < minEntrySeconds) {
      await _repository.clearRunningTimer(params.authUserId);
      return const Right(null);
    }

    final saved = await _save(params, total);
    if (saved.isRight()) {
      try {
        await _repository.clearRunningTimer(params.authUserId);
      } catch (_) {}
    }
    return saved;
  }

  Future<Either<Failure, TimeEntry?>> _save(
    PersistTimerStopParams params,
    int total,
  ) {
    if (params.timer.isDraft) {
      return _repository.createEntry(
        authUserId: params.authUserId,
        params: CreateTimeEntryParams(
          workDate: params.timer.workDate,
          durationSeconds: total,
          isBillable: params.timer.isBillable,
          projectId: params.timer.projectId,
          taskId: params.timer.taskId,
          description: params.timer.description,
        ),
      );
    }

    return _repository.patchEntry(
      authUserId: params.authUserId,
      params: PatchTimeEntryParams(
        entryId: params.timer.draftOrEntryId,
        durationSeconds: total,
      ),
    );
  }
}
