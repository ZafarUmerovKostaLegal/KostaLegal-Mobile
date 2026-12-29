import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/error/parallel.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/timesheet_dates.dart';
import '../../domain/tt_access.dart';
import '../../domain/usecases/time_tracking_usecases.dart';
import '../../domain/usecases/timesheet_workflow.dart';
import '../tt_global_timer_controller.dart';
import 'timesheet_event.dart';
import 'timesheet_state.dart';

class TimesheetBloc extends Bloc<TimesheetEvent, TimesheetState> {
  TimesheetBloc({
    required LoadTimesheetEntries loadEntries,
    required CreateTimeEntry createEntry,
    required PatchTimeEntry patchEntry,
    required DeleteTimeEntry deleteEntry,
    required PersistTimerStop persistTimerStop,
    required TimeTrackingRepository repository,
    TtGlobalTimerController? globalTimer,
    this.viewer,
    DateTime Function()? now,
  }) : _workflow = TimesheetWorkflow(repository, loadEntries),
       _createEntry = createEntry,
       _patchEntry = patchEntry,
       _deleteEntry = deleteEntry,
       _persistTimerStop = persistTimerStop,
       _globalTimer = globalTimer,
       _now = now ?? DateTime.now,
       super(const TimesheetInitial()) {
    on<TimesheetEvent>(
      _onCommand,
      transformer: (events, mapper) => events
          .where(
            (event) =>
                event is! TimesheetTimerTicked &&
                event is! TimesheetExternalTimerChanged,
          )
          .asyncExpand(mapper),
    );
    on<TimesheetTimerTicked>(_onTimerTicked);
    on<TimesheetExternalTimerChanged>(_onExternalTimerChanged);
    _globalTimer?.addListener(_onGlobalTimerChanged);
    _globalTimer?.onStopped = () {
      if (!isClosed) add(const TimesheetRefreshed());
    };
  }

  final TimesheetWorkflow _workflow;
  final CreateTimeEntry _createEntry;
  final PatchTimeEntry _patchEntry;
  final DeleteTimeEntry _deleteEntry;
  final PersistTimerStop _persistTimerStop;
  final TtGlobalTimerController? _globalTimer;
  final DateTime Function() _now;
  final User? viewer;

  Timer? _tickTimer;
  static const _closedPeriod = 'Период закрыт для редактирования';

  void _onGlobalTimerChanged() {
    if (isClosed) return;
    final current = state;
    if (current is! TimesheetReady) return;
    final global = _globalTimer;
    if (global == null) return;
    final local = current.runningTimer;
    final remote = global.timer;
    final structural =
        local?.draftOrEntryId != remote?.draftOrEntryId ||
        local?.isPaused != remote?.isPaused ||
        (local == null) != (remote == null);
    if (!structural) return;
    add(const TimesheetExternalTimerChanged());
  }

  FutureOr<void> _onCommand(
    TimesheetEvent event,
    Emitter<TimesheetState> emit,
  ) => switch (event) {
    TimesheetStarted e => _onStarted(e, emit),
    TimesheetRefreshed e => _onRefreshed(e, emit),
    TimesheetViewModeChanged e => _onViewModeChanged(e, emit),
    TimesheetDateShifted e => _onDateShifted(e, emit),
    TimesheetDateSelected e => _onDateSelected(e, emit),
    TimesheetEntryAdded e => _onEntryAdded(e, emit),
    TimesheetEntryUpdated e => _onEntryUpdated(e, emit),
    TimesheetEntryDeleted e => _onEntryDeleted(e, emit),
    TimesheetWeekSubmitted e => _onWeekSubmitted(e, emit),
    TimesheetDayUnlocked e => _onDayUnlocked(e, emit),
    TimesheetTimerStarted e => _onTimerStarted(e, emit),
    TimesheetTimerStopped e => _onTimerStopped(e, emit),
    _ => null,
  };

  Future<Either<Failure, List<TtTask>>> listTasks({
    required String clientId,
    required String projectId,
  }) => _workflow.listTasks(clientId: clientId, projectId: projectId);

  @override
  Future<void> close() {
    _tickTimer?.cancel();
    _globalTimer?.removeListener(_onGlobalTimerChanged);
    if (_globalTimer?.onStopped != null) {
      _globalTimer!.onStopped = null;
    }
    return super.close();
  }

  Future<void> _onStarted(
    TimesheetStarted event,
    Emitter<TimesheetState> emit,
  ) async {
    final canOverride = event.canOverrideLock ?? canOverrideWeeklyLock(viewer);
    _tickTimer?.cancel();
    emit(const TimesheetLoading());
    try {
      await _globalTimer?.bindUser(event.authUserId);
      final anchorDate = TimesheetDates.dateOnly(_now());
      final timerFuture = _globalTimer?.timer != null
          ? Future<RunningTimer?>.value(_globalTimer!.timer)
          : _workflow.restoreTimer(event.authUserId);
      final projectsFuture = _workflow.loadProjects(event.authUserId);
      final periodFuture = _workflow.load(
        TimesheetLoadParams(
          authUserId: event.authUserId,
          anchorDate: anchorDate,
          viewMode: TimesheetViewMode.day,
        ),
        now: _now(),
      );
      final (timer, projects, period) = await unwrapParallel(
        (timerFuture, projectsFuture, periodFuture).wait,
      );
      await _emitLoaded(
        emit,
        authUserId: event.authUserId,
        anchorDate: anchorDate,
        viewMode: TimesheetViewMode.day,
        runningTimer: timer,
        projects: projects.getOrElse(() => const []),
        canOverride: canOverride,
        preloaded: Future.value(period),
      );
    } catch (error) {
      emit(TimesheetFailure(userErrorText(error)));
    }
  }

  Future<void> _onRefreshed(
    TimesheetRefreshed event,
    Emitter<TimesheetState> emit,
  ) async {
    try {
      final current = state;
      if (current is! TimesheetReady) return;
      final projectsFuture = _workflow.loadProjects(current.authUserId);
      final periodFuture = _workflow.load(
        TimesheetLoadParams(
          authUserId: current.authUserId,
          anchorDate: current.anchorDate,
          viewMode: current.viewMode,
        ),
        now: _now(),
        lastKnownSubmission: current.weekSubmitted,
      );
      final (projects, period) = await (projectsFuture, periodFuture).wait;
      await _reload(
        emit,
        current.copyWith(projects: projects.getOrElse(() => current.projects)),
        preloaded: Future.value(period),
      );
    } finally {
      event.onComplete?.call();
    }
  }

  Future<void> _onViewModeChanged(
    TimesheetViewModeChanged event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    if (event.mode == current.viewMode) return;
    final needsReload =
        event.mode == TimesheetViewMode.calendar ||
        current.viewMode == TimesheetViewMode.calendar;
    if (needsReload) {
      await _reload(emit, current, viewMode: event.mode);
    } else {
      emit(current.copyWith(viewMode: event.mode, clearError: true));
    }
  }

  Future<void> _onDateShifted(
    TimesheetDateShifted event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    await _reload(
      emit,
      current,
      anchorDate: TimesheetDates.shift(
        current.anchorDate,
        current.viewMode,
        event.deltaDays,
      ),
    );
  }

  Future<void> _onDateSelected(
    TimesheetDateSelected event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    await _reload(
      emit,
      current,
      anchorDate: TimesheetDates.dateOnly(event.date),
      viewMode: event.viewMode,
    );
  }

  Future<void> _onDayUnlocked(
    TimesheetDayUnlocked event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    emit(
      current.copyWith(
        unlockedDays: {...current.unlockedDays, event.workDate},
        clearError: true,
        clearMessage: true,
      ),
    );
  }

  bool _editsBlocked(TimesheetReady current, [String? workDate]) {
    if (current.canOverrideLock) return false;
    final activeDay = current.activeDayYmd;
    final targetDay = workDate ?? activeDay;
    final now = _now();
    return current.isDayClosed(activeDay, now) ||
        current.isDayClosed(targetDay, now);
  }

  String? _workDateOf(TimesheetReady current, String entryId) {
    for (final entry in current.weekEntries) {
      if (entry.id == entryId) return entry.workDate;
    }
    return null;
  }

  Future<void> _onEntryAdded(
    TimesheetEntryAdded event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    final workDate = event.workDate ?? current.activeDayYmd;
    if (_editsBlocked(current, workDate)) {
      emit(current.copyWith(actionError: _closedPeriod));
      return;
    }
    emit(current.copyWith(busy: true, clearError: true, clearMessage: true));

    final result = await _createEntry(
      CreateTimeEntryArgs(
        authUserId: current.authUserId,
        body: CreateTimeEntryParams(
          workDate: workDate,
          durationSeconds: event.durationSeconds,
          isBillable: event.isBillable,
          projectId: event.projectId,
          taskId: event.taskId,
          description: event.description.trim().isEmpty
              ? null
              : event.description.trim(),
        ),
      ),
    );

    await _finishEdit(emit, current, result);
  }

  Future<void> _onEntryUpdated(
    TimesheetEntryUpdated event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    if (_editsBlocked(current, _workDateOf(current, event.entryId)) ||
        _editsBlocked(current, event.workDate)) {
      emit(current.copyWith(actionError: _closedPeriod));
      return;
    }
    emit(current.copyWith(busy: true, clearError: true, clearMessage: true));

    final result = await _patchEntry(
      PatchTimeEntryArgs(
        authUserId: current.authUserId,
        body: PatchTimeEntryParams(
          entryId: event.entryId,
          workDate: event.workDate,
          durationSeconds: event.durationSeconds,
          isBillable: event.isBillable,
          projectId: event.projectId,
          taskId: event.taskId,
          description: event.description.trim().isEmpty
              ? null
              : event.description.trim(),
        ),
      ),
    );

    await _finishEdit(emit, current, result);
  }

  Future<void> _onEntryDeleted(
    TimesheetEntryDeleted event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    if (_editsBlocked(current, _workDateOf(current, event.entryId))) {
      emit(current.copyWith(actionError: _closedPeriod));
      return;
    }
    emit(current.copyWith(busy: true, clearError: true));

    final result = await _deleteEntry(
      DeleteTimeEntryArgs(
        authUserId: current.authUserId,
        entryId: event.entryId,
      ),
    );

    await _finishEdit(emit, current, result);
  }

  Future<void> _finishEdit<T>(
    Emitter<TimesheetState> emit,
    TimesheetReady current,
    Either<Failure, T> result,
  ) => result.fold(
    (failure) async => emit(
      current.copyWith(
        busy: false,
        clearMessage: true,
        actionError: failure.message,
      ),
    ),
    (_) => _reload(
      emit,
      current,
      reloadFailurePrefix: 'Изменения сохранены. Не удалось обновить',
    ),
  );

  Future<void> _onWeekSubmitted(
    TimesheetWeekSubmitted event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady || current.weekSubmitted) return;
    emit(current.copyWith(busy: true, clearError: true, clearMessage: true));
    final result = await _workflow.submitWeek(
      current.authUserId,
      current.activeDayYmd,
    );
    await result.fold(
      (f) async => emit(
        current.copyWith(
          busy: false,
          clearMessage: true,
          actionError: f.message,
        ),
      ),
      (submission) => _reload(
        emit,
        current,
        justSubmitted: submission.isSubmitted,
        actionMessage: 'Неделя отправлена на проверку',
      ),
    );
  }

  Future<void> _onTimerStarted(
    TimesheetTimerStarted event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    if (current.runningTimer != null || _globalTimer?.isActive == true) {
      emit(current.copyWith(actionError: 'Таймер уже запущен'));
      return;
    }
    if (_editsBlocked(current)) {
      emit(current.copyWith(actionError: _closedPeriod));
      return;
    }

    final workDate = event.workDate ?? current.activeDayYmd;
    final global = _globalTimer;
    if (global != null) {
      await global.ensureUser(current.authUserId);
      final ok = await global.start(
        workDate: workDate,
        projectId: event.projectId,
        projectName: event.projectName,
        taskId: event.taskId,
        description: event.description,
        isBillable: event.isBillable,
      );
      if (emit.isDone) return;
      if (!ok) {
        emit(
          current.copyWith(
            clearMessage: true,
            actionError: global.lastError ?? 'Не удалось запустить таймер',
          ),
        );
        return;
      }
      final timer = global.timer;
      _syncTicker(timer);
      emit(
        current.copyWith(
          runningTimer: timer,
          timerElapsedSeconds: global.elapsedSeconds,
          clearError: true,
          clearMessage: true,
        ),
      );
      return;
    }

    final now = _now();
    final draftId = 'te_${now.millisecondsSinceEpoch}';
    final timer = RunningTimer(
      draftOrEntryId: draftId,
      startedAt: now,
      workDate: workDate,
      description: event.description,
      isBillable: event.isBillable,
      projectId: event.projectId,
      projectName: event.projectName,
      taskId: event.taskId,
    );
    try {
      await _workflow.startTimer(current.authUserId, timer);
    } catch (error) {
      emit(
        current.copyWith(clearMessage: true, actionError: userErrorText(error)),
      );
      return;
    }
    if (emit.isDone) return;
    _syncTicker(timer);
    emit(
      current.copyWith(
        runningTimer: timer,
        timerElapsedSeconds: 0,
        clearError: true,
        clearMessage: true,
      ),
    );
  }

  Future<void> _onTimerStopped(
    TimesheetTimerStopped event,
    Emitter<TimesheetState> emit,
  ) async {
    final current = state;
    if (current is! TimesheetReady) return;
    final global = _globalTimer;
    if (global != null && global.isActive) {
      emit(current.copyWith(busy: true, clearError: true));
      await global.stop();
      if (emit.isDone) return;
      if (global.lastError != null) {
        emit(
          current.copyWith(
            busy: false,
            actionError: global.lastError,
            runningTimer: global.timer,
            timerElapsedSeconds: global.elapsedSeconds,
          ),
        );
        return;
      }
      await _reload(
        emit,
        current.copyWith(clearTimer: true, timerElapsedSeconds: 0),
      );
      return;
    }

    final timer = current.runningTimer;
    if (timer == null) return;

    _tickTimer?.cancel();
    emit(current.copyWith(busy: true, clearError: true));

    final Either<Failure, TimeEntry?> result;
    try {
      result = await _persistTimerStop(
        PersistTimerStopParams(
          authUserId: current.authUserId,
          timer: timer,
          stoppedAt: _now(),
        ),
      );
    } catch (error) {
      if (emit.isDone) return;
      _syncTicker(timer);
      emit(
        current.copyWith(
          busy: false,
          clearMessage: true,
          actionError: userErrorText(error),
        ),
      );
      return;
    }

    await result.fold(
      (f) async {
        emit(
          current.copyWith(
            busy: false,
            actionError: f.message,
            clearTimer: true,
            timerElapsedSeconds: 0,
          ),
        );
      },
      (_) => _reload(
        emit,
        current.copyWith(clearTimer: true, timerElapsedSeconds: 0),
      ),
    );
  }

  void _onTimerTicked(
    TimesheetTimerTicked event,
    Emitter<TimesheetState> emit,
  ) {
    final current = state;
    if (current is! TimesheetReady || current.runningTimer == null) return;
    final elapsed =
        _globalTimer?.elapsedSeconds ??
        current.runningTimer!.elapsedSeconds(_now());
    emit(current.copyWith(timerElapsedSeconds: elapsed));
  }

  void _onExternalTimerChanged(
    TimesheetExternalTimerChanged event,
    Emitter<TimesheetState> emit,
  ) {
    final current = state;
    if (current is! TimesheetReady) return;
    final global = _globalTimer;
    if (global == null) return;
    final timer = global.timer;
    if (timer == null && current.runningTimer == null) return;
    _syncTicker(timer);
    emit(
      current.copyWith(
        runningTimer: timer,
        clearTimer: timer == null,
        timerElapsedSeconds: global.elapsedSeconds,
        busy: global.busy,
        clearError: true,
      ),
    );
  }

  Future<void> _reload(
    Emitter<TimesheetState> emit,
    TimesheetReady current, {
    DateTime? anchorDate,
    TimesheetViewMode? viewMode,
    bool justSubmitted = false,
    String? actionMessage,
    String? reloadFailurePrefix,
    Future<Either<Failure, TimesheetPeriod>>? preloaded,
  }) => _emitLoaded(
    emit,
    authUserId: current.authUserId,
    anchorDate: anchorDate ?? current.anchorDate,
    viewMode: viewMode ?? current.viewMode,
    runningTimer: current.runningTimer,
    projects: current.projects,
    canOverride: current.canOverrideLock,
    previous: current,
    justSubmitted: justSubmitted,
    actionMessage: actionMessage,
    reloadFailurePrefix: reloadFailurePrefix,
    preloaded: preloaded,
  );

  Future<void> _emitLoaded(
    Emitter<TimesheetState> emit, {
    required int authUserId,
    required DateTime anchorDate,
    required TimesheetViewMode viewMode,
    required List<TimesheetProjectOption> projects,
    required bool canOverride,
    RunningTimer? runningTimer,
    TimesheetReady? previous,
    bool justSubmitted = false,
    String? actionMessage,
    String? reloadFailurePrefix,
    Future<Either<Failure, TimesheetPeriod>>? preloaded,
  }) async {
    final ymd = TimesheetDates.ymd(anchorDate);
    final result =
        await (preloaded ??
            _workflow.load(
              TimesheetLoadParams(
                authUserId: authUserId,
                anchorDate: anchorDate,
                viewMode: viewMode,
              ),
              now: _now(),
              lastKnownSubmission:
                  previous != null &&
                      TimesheetWorkflow.sameReportingWeek(
                        previous.activeDayYmd,
                        ymd,
                      )
                  ? previous.weekSubmitted
                  : null,
              justSubmitted: justSubmitted,
            ));
    if (emit.isDone) return;

    result.fold(
      (failure) {
        if (previous == null) {
          emit(TimesheetFailure(failure.message));
          return;
        }
        final submitted = justSubmitted || previous.weekSubmitted;
        emit(
          previous.copyWith(
            busy: false,
            weekSubmitted: submitted,
            periodLocked: TimesheetWorkflow.isLocked(
              previous.activeDayYmd,
              now: _now(),
              weekSubmitted: submitted,
            ),
            actionMessage: actionMessage,
            clearMessage: actionMessage == null,
            actionError: switch ((actionMessage, reloadFailurePrefix)) {
              (final message?, _) =>
                '$message. Не удалось обновить: ${failure.message}',
              (_, final prefix?) => '$prefix: ${failure.message}',
              _ => failure.message,
            },
          ),
        );
      },
      (period) {
        _syncTicker(runningTimer);
        emit(
          TimesheetReady(
            authUserId: authUserId,
            anchorDate: anchorDate,
            viewMode: viewMode,
            weekEntries: period.entries,
            projects: projects,
            weekSubmitted: period.weekSubmitted,
            periodLocked: period.periodLocked,
            canOverrideLock: canOverride,
            unlockedDays: previous?.unlockedDays ?? const {},
            runningTimer: runningTimer,
            timerElapsedSeconds: runningTimer?.elapsedSeconds(_now()) ?? 0,
            actionMessage: actionMessage,
            actionError: actionMessage == null
                ? period.statusFailure?.message
                : null,
            busy: false,
          ),
        );
      },
    );
  }

  void _syncTicker(RunningTimer? timer) {
    if (_globalTimer != null) {
      _tickTimer?.cancel();
      _tickTimer = null;
      return;
    }
    if (timer == null || timer.isPaused) {
      _tickTimer?.cancel();
      _tickTimer = null;
    } else if (_tickTimer?.isActive != true) {
      _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!isClosed) add(const TimesheetTimerTicked());
      });
    }
  }
}
