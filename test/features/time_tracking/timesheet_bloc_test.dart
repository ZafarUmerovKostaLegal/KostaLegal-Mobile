import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/timesheet_dates.dart';
import 'package:kosta_legal/features/time_tracking/domain/usecases/time_tracking_usecases.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_bloc.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_event.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_state.dart';

import 'fake_time_tracking_repository.dart';

void main() {
  late FakeTimeTrackingRepository repo;
  late TimesheetBloc bloc;
  late DateTime clock;

  setUp(() {
    repo = FakeTimeTrackingRepository();
    clock = DateTime.utc(2024, 3, 2, 8);
    bloc = TimesheetBloc(
      loadEntries: LoadTimesheetEntries(repo),
      createEntry: CreateTimeEntry(repo),
      patchEntry: PatchTimeEntry(repo),
      deleteEntry: DeleteTimeEntry(repo),
      persistTimerStop: PersistTimerStop(repo),
      repository: repo,
      now: () => clock,
    );
    addTearDown(bloc.close);
  });

  Future<TimesheetReady> whenReady(
    TimesheetEvent event,
    bool Function(TimesheetReady state) predicate,
  ) {
    final next = bloc.stream
        .where((s) => s is TimesheetReady && predicate(s))
        .cast<TimesheetReady>()
        .first
        .timeout(const Duration(seconds: 2));
    bloc.add(event);
    return next;
  }

  Future<TimesheetReady> start({bool canOverride = false}) =>
      whenReady(TimesheetStarted(7, canOverrideLock: canOverride), (_) => true);

  test('an unlocked day accepts entries and survives reloads', () async {
    await start();
    await whenReady(
      TimesheetDateSelected(DateTime(2024, 2, 14)),
      (s) => s.activeDayYmd == '2024-02-14',
    );
    const entry = TimesheetEntryAdded(
      durationSeconds: 3600,
      description: 'Правка',
      isBillable: true,
    );
    final blocked = await whenReady(entry, (s) => s.actionError != null);
    expect(blocked.editsBlocked, isTrue);
    expect(repo.creates, isEmpty);

    await whenReady(
      const TimesheetDayUnlocked('2024-02-14'),
      (s) => !s.editsBlocked,
    );
    final saved = await whenReady(entry, (s) => s.weekEntries.isNotEmpty);
    expect(repo.creates.single.workDate, '2024-02-14');
    expect(saved.unlockedDays, {'2024-02-14'});
    final next = await whenReady(
      const TimesheetDateShifted(1),
      (s) => s.activeDayYmd == '2024-02-15',
    );
    expect(next.editsBlocked, isTrue);
  });

  test('queued shifts apply in order to the latest date', () async {
    await start();
    final blocked = Completer<void>();
    final entered = Completer<void>();
    repo.beforeListEntries = (_) {
      if (entered.isCompleted) return Future.value();
      entered.complete();
      return blocked.future;
    };
    final monday = whenReady(
      const TimesheetDateShifted(1),
      (s) => s.activeDayYmd == '2024-03-04',
    );
    await entered.future;
    bloc.add(const TimesheetDateShifted(1));
    blocked.complete();
    expect((await monday).viewMode, TimesheetViewMode.day);
    expect(repo.entryRequests.map((r) => r.from), [
      '2024-02-26',
      '2024-02-26',
      '2024-03-04',
    ]);
  });

  test('selecting a calendar day loads its week in one transition', () async {
    await start();
    await whenReady(
      const TimesheetViewModeChanged(TimesheetViewMode.calendar),
      (s) => s.viewMode == TimesheetViewMode.calendar,
    );
    final day = await whenReady(
      TimesheetDateSelected(
        DateTime(2024, 3, 15, 22),
        viewMode: TimesheetViewMode.day,
      ),
      (s) => s.viewMode == TimesheetViewMode.day,
    );
    expect(day.activeDayYmd, '2024-03-15');
    expect(repo.entryRequests.last, (
      userId: 7,
      from: '2024-03-11',
      to: '2024-03-17',
    ));
    expect(repo.entryRequests, hasLength(3));
  });

  test(
    'a failed save clears busy, preserves the period, and can be retried',
    () async {
      await start();
      const add = TimesheetEntryAdded(
        durationSeconds: 5400,
        description: '  review  ',
        isBillable: false,
        projectId: 'p7',
        taskId: 't7',
      );
      repo.saveFailure = const ServerFailure('save rejected');
      final failed = await whenReady(
        add,
        (s) => s.actionError == 'save rejected',
      );
      expect(failed.busy, isFalse);
      expect(failed.activeDayYmd, '2024-03-02');
      expect(
        repo.creates.single,
        const CreateTimeEntryParams(
          workDate: '2024-03-02',
          durationSeconds: 5400,
          isBillable: false,
          projectId: 'p7',
          taskId: 't7',
          description: 'review',
        ),
      );
      repo.saveFailure = null;
      final saved = await whenReady(add, (s) => s.dayTotalSeconds == 5400);
      expect(saved.busy, isFalse);
      expect(saved.actionError, isNull);
    },
  );

  test('a completed save is distinct from a failed follow-up load', () async {
    await start();
    repo.entryLoadFailure = const NetworkFailure('offline');
    final result = await whenReady(
      const TimesheetEntryAdded(
        durationSeconds: 3600,
        description: '',
        isBillable: true,
      ),
      (s) => !s.busy && s.actionError != null,
    );
    expect(result.actionError, contains('Изменения сохранены'));
    expect(result.actionError, contains('offline'));
    expect(result.activeDayYmd, '2024-03-02');
    expect(repo.creates, hasLength(1));
    expect(repo.entries, hasLength(1));
  });

  test(
    'moving an entry to a closed date is rejected unless allowed to override',
    () async {
      await start();
      repo.entries.add(
        const TimeEntry(
          id: 'one',
          authUserId: 7,
          workDate: '2024-03-02',
          durationSeconds: 100,
          isBillable: true,
        ),
      );
      const update = TimesheetEntryUpdated(
        entryId: 'one',
        durationSeconds: 3600,
        description: 'new',
        isBillable: true,
        workDate: '2024-02-19',
      );
      final denied = await whenReady(update, (s) => s.actionError != null);
      expect(denied.busy, isFalse);
      expect(repo.updates, isEmpty);
      await whenReady(
        const TimesheetStarted(7, canOverrideLock: true),
        (s) => s.canOverrideLock,
      );
      await whenReady(update, (s) => !s.busy && s.actionError == null);
      expect(repo.updates.single.workDate, '2024-02-19');
    },
  );

  test(
    'submission failure can be retried; successful submission survives reload failure',
    () async {
      clock = DateTime.utc(2024, 3, 1, 8);
      await start();
      repo.submissionFailure = const ServerFailure('not submitted');
      final rejected = await whenReady(
        const TimesheetWeekSubmitted(),
        (s) => s.actionError == 'not submitted',
      );
      expect(rejected.weekSubmitted, isFalse);
      expect(rejected.busy, isFalse);
      repo
        ..submissionFailure = null
        ..entryLoadFailure = const NetworkFailure('offline');
      final accepted = await whenReady(
        const TimesheetWeekSubmitted(),
        (s) => s.weekSubmitted,
      );
      expect(accepted.busy, isFalse);
      expect(accepted.actionError, contains('offline'));
      final refreshed = Completer<void>();
      bloc
        ..add(const TimesheetWeekSubmitted())
        ..add(TimesheetRefreshed(onComplete: refreshed.complete));
      await refreshed.future.timeout(const Duration(seconds: 2));
      expect(repo.submits, [
        (userId: 7, workDate: '2024-03-01'),
        (userId: 7, workDate: '2024-03-01'),
      ]);
    },
  );

  test('refresh completes on failure and keeps the selected period', () async {
    await start();
    repo.entryLoadFailure = const NetworkFailure('offline');
    final completion = Completer<void>();
    bloc.add(TimesheetRefreshed(onComplete: completion.complete));
    await completion.future.timeout(const Duration(seconds: 2));
    expect(
      bloc.state,
      isA<TimesheetReady>()
          .having((s) => s.activeDayYmd, 'active day', '2024-03-02')
          .having((s) => s.actionError, 'error', 'offline'),
    );
  });
}
