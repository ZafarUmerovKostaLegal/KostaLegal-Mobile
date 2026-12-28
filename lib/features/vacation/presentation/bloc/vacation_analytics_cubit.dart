import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/repositories/vacation_repository.dart';
import '../../domain/repositories/vacation_schedule_repository.dart';
import '../../domain/utils/vacation_analytics.dart';

class VacationAnalyticsState extends Equatable {
  const VacationAnalyticsState({
    required this.year,
    this.loading = false,
    this.report,
    this.teamsMissing = false,
    this.error,
  });

  final int year;
  final bool loading;
  final VacationReport? report;
  final bool teamsMissing;
  final String? error;

  @override
  List<Object?> get props => [year, loading, report, teamsMissing, error];
}

class VacationAnalyticsCubit extends Cubit<VacationAnalyticsState> {
  VacationAnalyticsCubit({
    required VacationRepository repository,
    required VacationScheduleRepository schedule,
    required int year,
    required String today,
  }) : _repository = repository,
       _schedule = schedule,
       _today = today,
       super(VacationAnalyticsState(year: year));

  final VacationRepository _repository;
  final VacationScheduleRepository _schedule;
  final String _today;
  int _version = 0;

  Future<void> load([int? newYear]) async {
    final version = ++_version;
    final year = newYear ?? state.year;
    emit(
      VacationAnalyticsState(
        year: year,
        loading: true,
        report: year == state.year ? state.report : null,
        teamsMissing: state.teamsMissing,
      ),
    );
    final loadingTeams = _schedule.teams().then<List<VacationTeam>?>(
      (teams) => teams,
      onError: (_) => null,
    );
    final loadingHidden = _schedule.hidden().catchError(
      (_) => const RosterHidden(),
    );
    final loadingRequests = _repository
        .fetchRequests(LeaveScope.all)
        .catchError((_) => const <LeaveRequest>[]);
    try {
      final [people, absences] = await Future.wait<List<Object>>([
        _schedule.people(year),
        _repository.fetchAbsenceDays(year),
      ]);
      final teams = await loadingTeams;
      final hidden = await loadingHidden;
      final requests = await loadingRequests;
      if (version != _version || isClosed) return;
      emit(
        VacationAnalyticsState(
          year: year,
          teamsMissing: teams == null,
          report: buildVacationReport(
            year: year,
            today: _today,
            people: people.cast<SchedulePerson>().where(
              (person) => !hidden.contains(person),
            ),
            teams: teams ?? const [],
            absences: absences.cast<AbsenceDay>(),
            requests: requests,
          ),
        ),
      );
    } catch (error) {
      if (version != _version || isClosed) return;
      emit(
        VacationAnalyticsState(
          year: year,
          report: state.report,
          teamsMissing: state.teamsMissing,
          error: userErrorText(error),
        ),
      );
    }
  }
}
