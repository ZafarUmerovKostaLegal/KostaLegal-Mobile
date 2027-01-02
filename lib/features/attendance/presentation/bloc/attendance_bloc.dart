import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/use_cases/attendance_reports.dart';
import '../../domain/utils/attendance_logic.dart';
import 'attendance_event.dart';
import 'attendance_state.dart';

class _RefreshRequested extends AttendanceRefreshed {
  const _RefreshRequested(this.result);

  final Completer<void> result;
}

class AttendanceBloc extends Bloc<AttendanceEvent, AttendanceState> {
  AttendanceBloc({
    required AttendanceRepository repository,
    String Function() today = todayIsoDate,
    this.now = DateTime.now,
  }) : _repository = repository,
       _reports = AttendanceReports(repository),
       _today = today,
       super(AttendanceState.initial(today())) {
    on<AttendanceStarted>(_onStarted);
    on<AttendanceRefreshed>(_onRefreshed);
    on<AttendanceDaySelected>(
      (e, emit) => _setPeriod(emit, e.day, e.day, anchor: e.day),
    );
    on<AttendanceWeekShifted>(_onWeekShifted);
    on<AttendancePeriodChanged>(_onPeriodChanged);
    on<AttendanceStatusFilterChanged>(
      (e, emit) => emit(
        state.copyWith(
          statusFilter: e.status,
          clearStatusFilter: e.status == null,
        ),
      ),
    );
    on<AttendanceEmployeesChanged>(
      (e, emit) => emit(
        state.copyWith(
          selectedKeys: Set.unmodifiable(e.keys),
          view: e.keys.length == 1 ? null : AttendanceView.summary,
        ),
      ),
    );
    on<AttendanceViewChanged>((e, emit) => emit(state.copyWith(view: e.view)));
    on<AttendanceEmployeeOpened>(
      (e, emit) => emit(
        state.copyWith(selectedKeys: {e.key}, view: AttendanceView.days),
      ),
    );
    on<AttendanceWorkdaySettingsSaved>(_onWorkdaySettingsSaved);
    on<AttendanceExplanationUploadRequested>(_onExplanationUpload);
  }

  final AttendanceRepository _repository;
  final AttendanceReports _reports;
  final String Function() _today;

  final DateTime Function() now;

  int _loadVersion = 0;
  bool _savingSettings = false;

  Future<void> refresh() {
    final result = Completer<void>();
    add(_RefreshRequested(result));
    return result.future;
  }

  Future<void> _onStarted(
    AttendanceStarted event,
    Emitter<AttendanceState> emit,
  ) async {
    await Future.wait([_loadSettings(emit), _reload(emit)]);
  }

  Future<void> _onRefreshed(
    AttendanceRefreshed event,
    Emitter<AttendanceState> emit,
  ) async {
    try {
      await _reload(emit);
    } finally {
      if (event is _RefreshRequested) event.result.complete();
    }
  }

  Future<void> _onWeekShifted(
    AttendanceWeekShifted event,
    Emitter<AttendanceState> emit,
  ) async {
    final anchor = shiftYmd(state.anchor, event.delta * 7);
    if (state.isPeriod) {
      emit(state.copyWith(anchor: anchor));
      return;
    }
    final today = _today();
    final day = anchor.compareTo(today) > 0 ? today : anchor;
    await _setPeriod(emit, day, day, anchor: day);
  }

  Future<void> _onPeriodChanged(
    AttendancePeriodChanged event,
    Emitter<AttendanceState> emit,
  ) {
    final (from, to) = event.from.compareTo(event.to) <= 0
        ? (event.from, event.to)
        : (event.to, event.from);
    final today = _today();
    return _setPeriod(
      emit,
      from,
      to,
      anchor: to.compareTo(today) > 0 ? today : to,
    );
  }

  Future<void> _setPeriod(
    Emitter<AttendanceState> emit,
    String from,
    String to, {
    required String anchor,
  }) async {
    if (from == state.dateFrom &&
        to == state.dateTo &&
        state.load == AttendanceLoad.ready) {
      emit(state.copyWith(anchor: anchor));
      return;
    }
    emit(state.copyWith(dateFrom: from, dateTo: to, anchor: anchor));
    await _reload(emit);
  }

  Future<void> _loadSettings(Emitter<AttendanceState> emit) async {
    if (_savingSettings) return;
    try {
      final settings = await _repository.fetchWorkdaySettings();
      if (_savingSettings) return;
      emit(state.copyWith(settings: settings, clearSettingsError: true));
    } catch (e) {
      emit(state.copyWith(settingsError: userErrorText(e)));
    }
  }

  Future<void> _reload(Emitter<AttendanceState> emit) async {
    final version = ++_loadVersion;
    final from = state.dateFrom;
    final to = state.dateTo;
    final today = _today();
    emit(
      state.copyWith(
        today: today,
        load: AttendanceLoad.loading,
        clearError: true,
      ),
    );
    try {
      final result = await _reports.load(
        dateFrom: from,
        dateTo: to,
        today: today,
      );
      if (version != _loadVersion) return;
      emit(
        state.copyWith(
          load: AttendanceLoad.ready,
          rows: result.rows,
          employees: mergeEmployees(state.employees, result.rows),
          workdayStart: result.workdayStart,
        ),
      );
    } catch (e) {
      if (version != _loadVersion) return;
      emit(
        state.copyWith(
          load: AttendanceLoad.failure,
          rows: const [],
          error: userErrorText(e),
        ),
      );
    }
  }

  Future<void> _onWorkdaySettingsSaved(
    AttendanceWorkdaySettingsSaved event,
    Emitter<AttendanceState> emit,
  ) async {
    if (_savingSettings) return;
    _savingSettings = true;
    try {
      final saved = await _repository.saveWorkdaySettings(event.settings);
      emit(
        state.copyWith(
          settings: saved,
          clearSettingsError: true,
          message: 'Настройки рабочего дня сохранены',
        ),
      );
    } catch (e) {
      _savingSettings = false;
      emit(
        state.copyWith(
          message: 'Не удалось сохранить настройки: ${userErrorText(e)}',
        ),
      );
      return;
    }
    _savingSettings = false;
    await _reload(emit);
  }

  Future<void> _onExplanationUpload(
    AttendanceExplanationUploadRequested event,
    Emitter<AttendanceState> emit,
  ) async {
    if (state.isUploading(event.rowKey)) return;
    final row = state.rowByKey(event.rowKey);
    if (row == null || !_reports.canUploadExplanation(row)) return;

    emit(state.copyWith(uploadingKeys: {...state.uploadingKeys, row.key}));
    try {
      await _reports.uploadExplanation(
        row: row,
        filePath: event.filePath,
        fileName: event.fileName,
      );
    } catch (e) {
      emit(
        state.copyWith(
          uploadingKeys: {...state.uploadingKeys}..remove(row.key),
          message: userErrorText(e),
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        uploadingKeys: {...state.uploadingKeys}..remove(row.key),
        message: 'Объяснительная загружена',
      ),
    );
    await _reload(emit);
  }
}
