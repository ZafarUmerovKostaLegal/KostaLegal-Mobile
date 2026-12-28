import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/repositories/vacation_repository.dart';
import '../../domain/repositories/vacation_schedule_repository.dart';
import '../../domain/utils/vacation_logic.dart';
import '../../domain/utils/year_calendar.dart';

class RequestYearState extends Equatable {
  const RequestYearState({
    required this.year,
    required this.month,
    required this.day,
    this.loading = true,
    this.error,
    this.inSchedule = true,
    this.marks = const {},
    this.everyone = const {},
    this.team,
    this.hiddenKinds = const {},
    this.showPeers = true,
    this.onlyTeam = false,
  });

  final int year;
  final int month;
  final String? day;
  final bool loading;
  final String? error;
  final bool inSchedule;
  final Map<String, OwnMark> marks;
  final PeerDays everyone;
  final PeerDays? team;
  final Set<AbsenceKey> hiddenKinds;
  final bool showPeers;
  final bool onlyTeam;

  bool get hasPeers => everyone.isNotEmpty || team != null;
  PeerDays get peers => (onlyTeam ? team : null) ?? everyone;
  PeerDays get shownPeers => showPeers ? peers : const {};

  Map<String, OwnMark> get shownMarks => {
    for (final MapEntry(:key, :value) in marks.entries)
      if (value.inRequest || !hiddenKinds.contains(value.kind)) key: value,
  };

  Map<AbsenceKey, int> get kindCounts {
    final counts = <AbsenceKey, int>{};
    for (final mark in marks.values) {
      counts.update(mark.kind, (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  int get clashDays => peers.keys.where(shownMarks.containsKey).length;

  List<PeerSummary> get monthPeers {
    final month = '$year-${this.month.toString().padLeft(2, '0')}';
    return summarizePeers(peers, from: '$month-01', to: '$month-31');
  }

  List<PeerSummary> get overlaps => summarizePeers(
    peers,
    from: '$year-01-01',
    to: '$year-12-31',
    where: shownMarks.containsKey,
  );

  RequestYearState copyWith({
    int? year,
    int? month,
    String? Function()? day,
    bool? loading,
    String? Function()? error,
    bool? inSchedule,
    Map<String, OwnMark>? marks,
    PeerDays? everyone,
    PeerDays? Function()? team,
    Set<AbsenceKey>? hiddenKinds,
    bool? showPeers,
    bool? onlyTeam,
  }) => RequestYearState(
    year: year ?? this.year,
    month: month ?? this.month,
    day: day == null ? this.day : day(),
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    inSchedule: inSchedule ?? this.inSchedule,
    marks: marks ?? this.marks,
    everyone: everyone ?? this.everyone,
    team: team == null ? this.team : team(),
    hiddenKinds: hiddenKinds ?? this.hiddenKinds,
    showPeers: showPeers ?? this.showPeers,
    onlyTeam: onlyTeam ?? this.onlyTeam,
  );

  @override
  List<Object?> get props => [
    year,
    month,
    day,
    loading,
    error,
    inSchedule,
    marks,
    everyone,
    team,
    hiddenKinds,
    showPeers,
    onlyTeam,
  ];
}

class RequestYearCubit extends Cubit<RequestYearState> {
  RequestYearCubit(this._repository, this._schedule, this.request)
    : super(_initial(request));

  final VacationRepository _repository;
  final VacationScheduleRepository _schedule;
  final LeaveRequest request;
  int _version = 0;

  static RequestYearState _initial(LeaveRequest request) {
    final from = vacationParseYmd(request.dateFrom);
    return RequestYearState(
      year: from.year,
      month: from.month,
      day: request.dateFrom,
    );
  }

  Future<void> load() async {
    final version = ++_version;
    final year = state.year;
    emit(state.copyWith(loading: true, error: () => null));
    final teams = _schedule.teams().then<List<VacationTeam>>(
      (value) => value,
      onError: (_) => const <VacationTeam>[],
    );
    final requests = _repository
        .fetchRequests(LeaveScope.all)
        .then<List<LeaveRequest>>(
          (value) => value,
          onError: (_) => const <LeaveRequest>[],
        );
    final absences = _repository.fetchAbsenceDays(year)..ignore();
    try {
      final people = await _schedule.people(year);
      final days = await absences;
      final booked = await requests;
      final userId = request.employeeUserId;
      final mates = userId == null
          ? const <int>{}
          : teammatesOf(userId, await teams);
      if (isClosed || version != _version) return;
      PeerDays peers(Set<int>? only) => peerDays(
        userId: userId,
        year: year,
        people: people,
        absences: days,
        requests: booked,
        only: only,
      );
      emit(
        state.copyWith(
          loading: false,
          inSchedule: people.any(
            (person) => userId != null && person.authUserId == userId,
          ),
          marks: ownMarks(
            request: request,
            year: year,
            people: people,
            absences: days,
          ),
          everyone: peers(null),
          team: () => mates.isEmpty ? null : peers(mates),
        ),
      );
    } catch (e) {
      if (isClosed || version != _version) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> setYear(int year) {
    if (year == state.year) return Future.value();
    final own = year == yearOf(request.dateFrom);
    emit(
      state.copyWith(
        year: year,
        month: own ? vacationParseYmd(request.dateFrom).month : null,
        day: () => own ? request.dateFrom : null,
        marks: const {},
        everyone: const {},
        team: () => null,
      ),
    );
    return load();
  }

  void setMonth(int month) {
    if (month < 1 || month > 12) return;
    emit(state.copyWith(month: month));
  }

  void select(String day) =>
      emit(state.copyWith(day: () => day, month: vacationParseYmd(day).month));

  void toggleKind(AbsenceKey kind) {
    final hidden = {...state.hiddenKinds};
    if (!hidden.remove(kind)) hidden.add(kind);
    emit(state.copyWith(hiddenKinds: hidden));
  }

  void setPeers(bool shown) => emit(state.copyWith(showPeers: shown));

  void setOnlyTeam(bool only) => emit(state.copyWith(onlyTeam: only));
}
