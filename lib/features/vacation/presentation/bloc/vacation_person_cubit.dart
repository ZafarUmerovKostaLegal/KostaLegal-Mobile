import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../attendance/domain/entities/attendance_marker.dart';
import '../../../attendance/domain/entities/workday_settings.dart';
import '../../../attendance/domain/repositories/attendance_markers_repository.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/repositories/vacation_schedule_repository.dart';
import '../../domain/utils/vacation_attendance.dart';
import '../../domain/utils/vacation_logic.dart';

class VacationPersonState extends Equatable {
  const VacationPersonState({
    this.loading = false,
    this.card,
    this.entries = const [],
    this.entriesError,
    this.passes,
    this.passesError,
    this.busy = false,
    this.changed = false,
    this.removed = false,
    this.error,
    this.message,
  });

  final bool loading;
  final PersonSchedule? card;
  final List<ManualEntry> entries;
  final String? entriesError;
  final PersonAttendance? passes;
  final String? passesError;
  final bool busy;
  final bool changed;
  final bool removed;
  final String? error;
  final ({int id, String text})? message;

  VacationPersonState copyWith({
    bool? loading,
    PersonSchedule? card,
    List<ManualEntry>? entries,
    String? Function()? entriesError,
    PersonAttendance? Function()? passes,
    String? Function()? passesError,
    bool? busy,
    bool? changed,
    bool? removed,
    String? Function()? error,
    String? message,
  }) => VacationPersonState(
    loading: loading ?? this.loading,
    card: card ?? this.card,
    entries: entries ?? this.entries,
    entriesError: entriesError == null ? this.entriesError : entriesError(),
    passes: passes == null ? this.passes : passes(),
    passesError: passesError == null ? this.passesError : passesError(),
    busy: busy ?? this.busy,
    changed: changed ?? this.changed,
    removed: removed ?? this.removed,
    error: error == null ? this.error : error(),
    message: message == null
        ? this.message
        : (id: (this.message?.id ?? 0) + 1, text: message),
  );

  @override
  List<Object?> get props => [
    loading,
    card,
    entries,
    entriesError,
    passes,
    passesError,
    busy,
    changed,
    removed,
    error,
    message,
  ];
}

class VacationPersonCubit extends Cubit<VacationPersonState> {
  VacationPersonCubit({
    required VacationScheduleRepository schedule,
    required this.personId,
    required this.year,
    required AttendanceMarkersRepository attendance,
    DateTime Function()? now,
  }) : _schedule = schedule,
       _attendance = attendance,
       _now = now ?? DateTime.now,
       super(const VacationPersonState());

  final VacationScheduleRepository _schedule;
  final AttendanceMarkersRepository _attendance;
  final DateTime Function() _now;
  int _passesRequest = 0;
  final int personId;
  final int year;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: () => null));
    String? entriesError;
    final loadingEntries = _schedule.entries(personId, year).catchError((
      Object error,
    ) {
      entriesError = userErrorText(error);
      return const <ManualEntry>[];
    });
    try {
      final card = await _schedule.person(personId, year);
      final entries = await loadingEntries;
      if (isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          card: card,
          entries: entries,
          entriesError: () => entriesError,
        ),
      );
      loadPasses();
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(error)));
    }
  }

  Future<void> loadPasses() async {
    final request = ++_passesRequest;
    final userId = state.card?.person.authUserId;
    emit(state.copyWith(passes: () => null, passesError: () => null));
    if (userId == null) return;
    final today = vacationYmd(_now());
    final (from, end) = ('$year-01-01', '$year-12-31');
    try {
      final (markers, workday) = await (
        from.compareTo(today) > 0
            ? Future.value(const <AttendanceMarker>[])
            : _attendance.markers(
                dateFrom: from,
                dateTo: end.compareTo(today) > 0 ? today : end,
                userId: userId,
              ),
        _attendance.workday().catchError((_) => WorkdaySettings.defaults),
      ).wait;
      if (isClosed || request != _passesRequest) return;
      emit(
        state.copyWith(
          passes: () => summarizePasses(
            markers,
            userId: userId,
            year: year,
            workday: workday,
          ),
        ),
      );
    } on ParallelWaitError<Object?, (AsyncError?, AsyncError?)> catch (error) {
      if (isClosed || request != _passesRequest) return;
      final cause = error.errors.$1?.error ?? error;
      emit(state.copyWith(passesError: () => userErrorText(cause)));
    }
  }

  Future<void> _change(
    String done,
    Future<VacationPersonState> Function(PersonSchedule card) work, {
    bool changed = true,
  }) async {
    final card = state.card;
    if (state.busy || card == null) return;
    emit(state.copyWith(busy: true));
    try {
      final next = await work(card);
      if (isClosed) return;
      emit(
        next.copyWith(
          busy: false,
          changed: state.changed || changed,
          message: done,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(busy: false, message: userErrorText(error)));
    }
  }

  Future<void> removeDay(int id) =>
      _change('День удалён из графика', (card) async {
        await _schedule.removeDay(id);
        return state.copyWith(
          card: card.copyWith(
            days: [
              for (final day in card.days)
                if (day.id != id) day,
            ],
          ),
        );
      });

  Future<void> removePerson() =>
      _change('Сотрудник удалён из графика', (_) async {
        await _schedule.removePerson(personId);
        return state.copyWith(removed: true);
      });

  Future<void> link(StaffOption? user) async {
    final before = state.card?.person.authUserId;
    await _link(user);
    if (!isClosed && state.card?.person.authUserId != before) {
      await loadPasses();
    }
  }

  Future<void> _link(StaffOption? user) => _change(
    user == null
        ? 'Связь с пользователем убрана'
        : 'Привязан пользователь ${user.name}',
    (card) async {
      await _schedule.link(personId, user);
      return state.copyWith(
        card: card.copyWith(
          person: SchedulePerson(
            id: card.person.id,
            name: card.person.name,
            note: card.person.note,
            authUserId: user?.userId,
            email: user?.email,
          ),
        ),
      );
    },
  );

  Future<void> removeEntry(ManualEntry entry) =>
      _change('Запись удалена', (card) async {
        await _schedule.removeEntry(entry.id);
        final fresh = await _schedule
            .person(personId, year)
            .catchError((_) => card);
        return state.copyWith(
          card: fresh,
          entries: [
            for (final item in state.entries)
              if (item.id != entry.id) item,
          ],
        );
      });

  Future<void> removeFile(ManualEntry entry, EntryFile file) =>
      _change('Документ удалён', (_) async {
        await _schedule.removeEntryFile(entry.id, file.id);
        return state.copyWith(
          entries: [
            for (final item in state.entries)
              item.id == entry.id ? item.without(file.id) : item,
          ],
        );
      }, changed: false);

  Future<void> uploadSigned(
    LeaveDocument document, {
    required String path,
    required String name,
  }) => _change('Подписанное заявление загружено', (card) async {
    final saved = await _schedule.uploadSigned(
      personId,
      document.requestId,
      path: path,
      name: name,
    );
    if (saved == null) {
      final fresh = await _schedule
          .person(personId, year)
          .catchError((_) => card);
      return state.copyWith(card: fresh);
    }
    return state.copyWith(
      card: card.copyWith(
        documents: [
          for (final item in card.documents)
            item.requestId == saved.requestId ? saved : item,
        ],
      ),
    );
  }, changed: false);
}
