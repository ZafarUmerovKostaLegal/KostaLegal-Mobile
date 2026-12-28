import '../entities/vacation_models.dart';
import '../entities/vacation_schedule_models.dart';
import 'vacation_dates.dart';
import 'vacation_logic.dart';
import 'vacation_staff.dart';

const teamLimitPercent = 40;
const vacationQuotaDays = 21;
const _continuousDays = 14;
const _continuousWorkingDays = 10;

const _counted = [AbsenceKey.annual, AbsenceKey.sick, AbsenceKey.dayOff];

typedef AbsenceSpan = ({String from, String to, AbsenceKey kind});

typedef ConflictPerson = ({String name, List<AbsenceSpan> spans});

typedef TeamConflict = ({
  String team,
  String from,
  String to,
  int away,
  int size,
  List<ConflictPerson> people,
});

typedef LoadCell = ({double share, bool over});

typedef LoadRow = ({String name, List<LoadCell> months});

typedef FreeWeek = ({String from, String to, int personDays});

class EmployeeVacation {
  const EmployeeVacation({
    required this.name,
    required this.team,
    required this.vacationDays,
    required this.sickDays,
    required this.dayOffDays,
    required this.hasLongBlock,
  });

  final String name;
  final String team;
  final int vacationDays;
  final int sickDays;
  final int dayOffDays;
  final bool hasLongBlock;

  int get remaining => vacationQuotaDays - vacationDays;
  bool get noVacation => vacationDays == 0 && !hasLongBlock;
  bool get shortBlock => vacationDays > 0 && !hasLongBlock;
  bool get overQuota => vacationDays > vacationQuotaDays;
}

class VacationReport {
  const VacationReport({
    required this.teamCount,
    required this.load,
    required this.conflicts,
    required this.freeWeeks,
    required this.employees,
    required this.looksAhead,
  });

  final int teamCount;
  final List<LoadRow> load;
  final List<TeamConflict> conflicts;
  final List<FreeWeek> freeWeeks;
  final List<EmployeeVacation> employees;
  final bool looksAhead;

  int _sum(int Function(EmployeeVacation row) of) =>
      employees.fold(0, (sum, row) => sum + of(row));

  int get vacationDays => _sum((row) => row.vacationDays);
  int get sickDays => _sum((row) => row.sickDays);
  int get withoutVacation => employees.where((row) => row.noVacation).length;
  double get averageVacation =>
      employees.isEmpty ? 0 : vacationDays / employees.length;
}

VacationReport buildVacationReport({
  required int year,
  required String today,
  required Iterable<SchedulePerson> people,
  required Iterable<VacationTeam> teams,
  required Iterable<AbsenceDay> absences,
  Iterable<LeaveRequest> requests = const [],
}) {
  final sortedTeams = sortTeams(teams);
  final staff = <int, SchedulePerson>{};
  final teamOf = <int, VacationTeam?>{};
  for (final person in people) {
    staff[person.id] = person;
    teamOf[person.id] = sortedTeams
        .where((team) => team.memberIds.contains(person.authUserId))
        .firstOrNull;
  }
  final groups = <(String, Set<int>, bool)>[
    for (final team in sortedTeams)
      if ({
            for (final id in staff.keys)
              if (teamOf[id]?.id == team.id) id,
          }
          case final members when members.isNotEmpty)
        (team.name, members, true),
    if ({
          for (final id in staff.keys)
            if (teamOf[id] == null) id,
        }
        case final loose when loose.isNotEmpty)
      (noTeamName, loose, false),
  ];

  final marked = <int, Map<AbsenceKey, Set<String>>>{};
  final away = <String, Set<int>>{};
  for (final day in absences) {
    final kind = absenceKeyOf(day.kind, day.kindCode);
    if (!staff.containsKey(day.employeeId) ||
        !_counted.contains(kind) ||
        !day.date.startsWith('$year-')) {
      continue;
    }
    final weekend = isWeekendDay(day.date);
    if (weekend && kind != AbsenceKey.annual) continue;
    marked
        .putIfAbsent(day.employeeId, () => {})
        .putIfAbsent(kind, () => {})
        .add(day.date);
    if (!weekend) away.putIfAbsent(day.date, () => {}).add(day.employeeId);
  }
  int awayOn(String date, [Set<int>? members]) {
    final ids = away[date];
    if (ids == null) return 0;
    return members == null ? ids.length : ids.where(members.contains).length;
  }

  final workdays = [
    for (final day in daysBetween('$year-01-01', '$year-12-31'))
      if (!isWeekendDay(day)) day,
  ];
  int monthOf(String day) => int.parse(day.substring(5, 7)) - 1;
  final perMonth = List.filled(12, 0);
  for (final day in workdays) {
    perMonth[monthOf(day)]++;
  }
  LoadRow loadRow(String name, Set<int> members) {
    final totals = List.filled(12, 0);
    for (final day in workdays) {
      totals[monthOf(day)] += awayOn(day, members);
    }
    return (
      name: name,
      months: [
        for (var month = 0; month < 12; month++)
          if (members.isEmpty
                  ? 0.0
                  : totals[month] / (members.length * perMonth[month])
              case final share)
            (share: share, over: share * 100 > teamLimitPercent),
      ],
    );
  }

  List<ConflictPerson> peopleAway(Set<int> members, String from, String to) => [
    for (final id in members)
      if (daysBetween(from, to).any((day) => away[day]?.contains(id) ?? false))
        (
          name: staff[id]!.name,
          spans: [
            for (final kind in _counted)
              for (final span in absenceSpans(marked[id]?[kind] ?? const {}))
                if (spansMeet(span, (from: from, to: to)))
                  (from: span.from, to: span.to, kind: kind),
          ],
        ),
  ]..sort((a, b) => compareNames(a.name, b.name));

  final conflicts = <TeamConflict>[];
  for (final (name, members, isTeam) in groups) {
    if (!isTeam) continue;
    final limit = members.length * teamLimitPercent ~/ 100;
    final allowed = limit < 1 ? 1 : limit;
    String? from;
    var to = '';
    var most = 0;
    void close() {
      if (from case final start?) {
        conflicts.add((
          team: name,
          from: start,
          to: to,
          away: most,
          size: members.length,
          people: peopleAway(members, start, to),
        ));
      }
      from = null;
      most = 0;
    }

    for (final day in workdays) {
      final count = awayOn(day, members);
      if (count <= allowed) {
        close();
        continue;
      }
      from ??= day;
      to = day;
      if (count > most) most = count;
    }
    close();
  }

  final first = '$year-01-01';
  final last = '$year-12-31';
  final current = today.compareTo(first) >= 0 && today.compareTo(last) <= 0;
  final weeks = <FreeWeek>[];
  for (
    var monday = _mondayFrom(current ? today : first);
    addDays(monday, 4).compareTo(last) <= 0;
    monday = addDays(monday, 7)
  ) {
    final friday = addDays(monday, 4);
    weeks.add((
      from: monday,
      to: friday,
      personDays: daysBetween(
        monday,
        friday,
      ).fold(0, (sum, day) => sum + awayOn(day)),
    ));
  }
  weeks.sort((a, b) {
    final byLoad = a.personDays.compareTo(b.personDays);
    return byLoad != 0 ? byLoad : a.from.compareTo(b.from);
  });

  final longBooked = {
    for (final request in requests)
      if (isBookedAnnual(request) &&
          request.dateFrom.compareTo(last) <= 0 &&
          request.dateTo.compareTo(first) >= 0 &&
          leaveDaysInclusive(request.dateFrom, request.dateTo) >=
              _continuousDays)
        request.employeeUserId,
  }..remove(null);
  final employees =
      [
        for (final person in staff.values)
          if (marked[person.id] ?? const <AbsenceKey, Set<String>>{}
              case final days)
            EmployeeVacation(
              name: person.name,
              team: teamOf[person.id]?.name ?? noTeamName,
              vacationDays: (days[AbsenceKey.annual] ?? const {})
                  .where((day) => !isWeekendDay(day))
                  .length,
              sickDays: days[AbsenceKey.sick]?.length ?? 0,
              dayOffDays: days[AbsenceKey.dayOff]?.length ?? 0,
              hasLongBlock:
                  longBooked.contains(person.authUserId) ||
                  _hasLongBlock(days[AbsenceKey.annual] ?? const {}),
            ),
      ]..sort((a, b) {
        final byDays = b.vacationDays.compareTo(a.vacationDays);
        return byDays != 0 ? byDays : compareNames(a.name, b.name);
      });

  return VacationReport(
    teamCount: groups.where((group) => group.$3).length,
    load: [
      for (final (name, members, _) in groups) loadRow(name, members),
      loadRow('Вся компания', staff.keys.toSet()),
    ],
    conflicts: conflicts,
    freeWeeks: weeks.take(5).toList()..sort((a, b) => a.from.compareTo(b.from)),
    employees: employees,
    looksAhead: today.compareTo(last) <= 0,
  );
}

String _mondayFrom(String day) =>
    addDays(day, (8 - vacationParseYmd(day).weekday) % 7);

List<DateSpan> absenceSpans(Iterable<String> dates) {
  final out = <DateSpan>[];
  for (final day in dates.toSet().toList()..sort()) {
    final last = out.lastOrNull;
    if (last != null && _continues(last.to, day)) {
      out.last = (from: last.from, to: day);
    } else {
      out.add((from: day, to: day));
    }
  }
  return out;
}

bool _continues(String previous, String next) {
  var skipped = 0;
  for (
    var day = addDays(previous, 1);
    day.compareTo(next) < 0;
    day = addDays(day, 1)
  ) {
    if (!isWeekendDay(day) && ++skipped > 1) return false;
  }
  return true;
}

bool _hasLongBlock(Set<String> dates) => absenceSpans(dates).any(
  (span) =>
      leaveDaysInclusive(span.from, span.to) >= _continuousDays ||
      daysBetween(
            span.from,
            span.to,
          ).where((day) => dates.contains(day) && !isWeekendDay(day)).length >=
          _continuousWorkingDays,
);
