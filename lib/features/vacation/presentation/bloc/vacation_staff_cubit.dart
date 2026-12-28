import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/repositories/vacation_schedule_repository.dart';

class VacationStaffState extends Equatable {
  const VacationStaffState({
    required this.year,
    this.loading = false,
    this.loaded = false,
    this.people = const [],
    this.teams = const [],
    this.roster = const RosterHidden(),
    this.busy = const {},
    this.syncError,
    this.error,
    this.message,
  });

  final int year;
  final bool loading;
  final bool loaded;
  final List<SchedulePerson> people;
  final List<VacationTeam> teams;
  final RosterHidden roster;
  final Set<int> busy;
  final String? syncError;
  final String? error;
  final ({int id, String text})? message;

  List<SchedulePerson> get visible => [
    for (final person in people)
      if (!roster.contains(person)) person,
  ];

  List<SchedulePerson> get hiddenPeople => [
    for (final person in people)
      if (roster.contains(person)) person,
  ];

  VacationStaffState copyWith({
    int? year,
    bool? loading,
    bool? loaded,
    List<SchedulePerson>? people,
    List<VacationTeam>? teams,
    RosterHidden? roster,
    Set<int>? busy,
    String? Function()? syncError,
    String? Function()? error,
    String? message,
  }) => VacationStaffState(
    year: year ?? this.year,
    loading: loading ?? this.loading,
    loaded: loaded ?? this.loaded,
    people: people ?? this.people,
    teams: teams ?? this.teams,
    roster: roster ?? this.roster,
    busy: busy ?? this.busy,
    syncError: syncError == null ? this.syncError : syncError(),
    error: error == null ? this.error : error(),
    message: message == null
        ? this.message
        : (id: (this.message?.id ?? 0) + 1, text: message),
  );

  @override
  List<Object?> get props => [
    year,
    loading,
    loaded,
    people,
    teams,
    roster,
    busy,
    syncError,
    error,
    message,
  ];
}

class VacationStaffCubit extends Cubit<VacationStaffState> {
  VacationStaffCubit({
    required VacationScheduleRepository schedule,
    required int year,
  }) : _schedule = schedule,
       super(VacationStaffState(year: year));

  final VacationScheduleRepository _schedule;
  int _version = 0;

  Future<void> load({int? year, bool sync = true}) async {
    final version = ++_version;
    final target = year ?? state.year;
    final sameYear = target == state.year;
    emit(
      state.copyWith(
        year: target,
        loading: true,
        loaded: sameYear && state.loaded,
        people: sameYear ? null : const [],
        error: () => null,
      ),
    );
    var syncError = state.syncError;
    if (sync) {
      try {
        await _schedule.sync(target);
        syncError = null;
      } catch (error) {
        syncError = userErrorText(error);
      }
      if (version != _version || isClosed) return;
    }
    final loadingTeams = _schedule.teams().catchError(
      (_) => const <VacationTeam>[],
    );
    final loadingRoster = _schedule.hidden().then<RosterHidden?>(
      (roster) => roster,
      onError: (_) => null,
    );
    try {
      final people = await _schedule.people(target);
      final teams = await loadingTeams;
      final roster = await loadingRoster;
      if (version != _version || isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          loaded: true,
          people: people,
          teams: teams,
          roster: roster,
          syncError: () => syncError,
        ),
      );
    } catch (error) {
      if (version != _version || isClosed) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(error)));
    }
  }

  Future<void> setHidden(SchedulePerson person, {required bool hidden}) async {
    if (state.busy.contains(person.id)) return;
    emit(state.copyWith(busy: {...state.busy, person.id}));
    try {
      final roster = await _schedule.setHidden(person, hidden: hidden);
      if (isClosed) return;
      emit(
        state.copyWith(
          roster: roster,
          busy: {...state.busy}..remove(person.id),
          message: hidden
              ? '${person.name} — скрыто из графика для всех'
              : '${person.name} — снова в графике',
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          busy: {...state.busy}..remove(person.id),
          message: userErrorText(error),
        ),
      );
    }
  }
}
