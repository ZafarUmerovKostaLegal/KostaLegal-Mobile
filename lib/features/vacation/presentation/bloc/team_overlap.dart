import '../../domain/entities/vacation_models.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/repositories/vacation_repository.dart';
import '../../domain/repositories/vacation_schedule_repository.dart';
import '../../domain/utils/vacation_logic.dart';
import '../../domain/utils/vacation_overlap.dart';

class TeamOverlap {
  TeamOverlap(this._repository, this._schedule);

  final VacationRepository _repository;
  final VacationScheduleRepository _schedule;

  List<VacationTeam>? _mine;
  List<VacationTeam>? _all;
  List<LeaveRequest>? _requests;
  final _people = <int, List<SchedulePerson>>{};
  final _absences = <int, List<AbsenceDay>>{};

  void clear() {
    _requests = null;
    _absences.clear();
  }

  Future<String?> warning({
    required int userId,
    required bool own,
    required String from,
    required String to,
  }) async {
    try {
      final teams = own
          ? _mine ??= await _schedule.myTeams()
          : _all ??= await _schedule.teams();
      if (!teams.any((team) => team.memberIds.contains(userId))) return null;
      final years = [
        for (
          var year = vacationParseYmd(from).year;
          year <= vacationParseYmd(to).year;
          year++
        )
          year,
      ];
      for (final year in years) {
        _people[year] ??= await _schedule.people(year);
        _absences[year] ??= await _repository.fetchAbsenceDays(year);
      }
      _requests ??= await _repository
          .fetchRequests(LeaveScope.all)
          .catchError((_) => const <LeaveRequest>[]);
      return teamOverlapWarning(
        userId: userId,
        from: from,
        to: to,
        teams: teams,
        people: [for (final year in years) ...?_people[year]],
        absences: [for (final year in years) ...?_absences[year]],
        requests: _requests ?? const [],
      );
    } catch (_) {
      return null;
    }
  }
}
