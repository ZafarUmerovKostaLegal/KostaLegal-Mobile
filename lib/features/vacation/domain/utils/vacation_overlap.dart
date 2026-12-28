import '../entities/vacation_models.dart';
import '../entities/vacation_schedule_models.dart';
import 'vacation_dates.dart';
import 'vacation_logic.dart';
import 'vacation_staff.dart';

String? teamOverlapWarning({
  required int userId,
  required String from,
  required String to,
  required Iterable<VacationTeam> teams,
  required Iterable<SchedulePerson> people,
  required Iterable<AbsenceDay> absences,
  required Iterable<LeaveRequest> requests,
}) {
  final mates = <int, Set<String>>{};
  for (final team in teams) {
    if (!team.memberIds.contains(userId)) continue;
    for (final id in team.memberIds) {
      if (id != userId) mates.putIfAbsent(id, () => {}).add(team.name);
    }
  }
  if (mates.isEmpty) return null;

  final names = <int, String>{};
  final spans = <int, List<DateSpan>>{};
  void remember(int? id, String name, DateSpan span) {
    if (id == null || !mates.containsKey(id)) return;
    if (name.trim().length > (names[id] ?? '').length) names[id] = name.trim();
    spans.putIfAbsent(id, () => []).add(span);
  }

  final byPerson = {for (final person in people) person.id: person};
  for (final day in absences) {
    if (absenceKeyOf(day.kind, day.kindCode) != AbsenceKey.annual) continue;
    final person = byPerson[day.employeeId];
    remember(person?.authUserId, person?.name ?? day.name, (
      from: day.date,
      to: day.date,
    ));
  }
  for (final request in requests) {
    if (!isBookedAnnual(request)) continue;
    remember(request.employeeUserId, request.employeeName, (
      from: request.dateFrom,
      to: request.dateTo,
    ));
  }

  final chosen = (from: from, to: to);
  final hits = <int, List<DateSpan>>{
    for (final MapEntry(:key, :value) in spans.entries)
      if (mergeSpans(value).where((span) => spansMeet(span, chosen)).toList()
          case final met when met.isNotEmpty)
        key: met,
  };
  if (hits.isEmpty) return null;
  String nameOf(int id) => names[id] ?? 'Коллега';
  final ids = hits.keys.toList()
    ..sort((a, b) => compareNames(nameOf(a), nameOf(b)));
  final shown = ids.take(3);
  final teamNames = {for (final id in shown) ...mates[id]!}.toList()
    ..sort(compareNames);
  final where = switch (teamNames) {
    [final one] => 'В команде «$one»',
    [final one, final two] => 'В командах «$one» и «$two»',
    _ => 'В ваших командах',
  };
  final listed = [
    for (final id in shown)
      '${nameOf(id)} (${hits[id]!.map((s) => formatVacationRange(s.from, s.to)).join(', ')})',
  ].join(', ');
  final rest = ids.length - shown.length;
  return '$where на эти даты уже забронирован отпуск: $listed'
      '${rest > 0 ? ' и ещё $rest' : ''}.';
}
