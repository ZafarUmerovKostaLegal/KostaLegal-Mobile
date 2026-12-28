import '../entities/vacation_models.dart';
import '../entities/vacation_schedule_models.dart';
import 'vacation_dates.dart';
import 'vacation_logic.dart';
import 'vacation_staff.dart';

typedef OwnMark = ({AbsenceKey kind, bool inRequest, bool inSchedule});
typedef PeerDay = ({int userId, String name, AbsenceKey kind});
typedef KindRange = ({String from, String to, AbsenceKey kind, int days});
typedef OwnRun = ({KindRange range, bool inRequest});
typedef PeerDays = Map<String, List<PeerDay>>;

class PeerSummary {
  const PeerSummary(this.userId, this.name, this.ranges);

  final int userId;
  final String name;
  final List<KindRange> ranges;

  int get days => ranges.fold(0, (sum, range) => sum + range.days);
}

int yearOf(String ymd) => vacationParseYmd(ymd).year;

Set<int> teammatesOf(int userId, Iterable<VacationTeam> teams) => {
  for (final team in teams)
    if (team.memberIds.contains(userId)) ...team.memberIds,
}..remove(userId);

Map<String, OwnMark> ownMarks({
  required LeaveRequest request,
  required int year,
  required Iterable<SchedulePerson> people,
  required Iterable<AbsenceDay> absences,
}) {
  final personIds = {
    for (final person in people)
      if (person.authUserId != null &&
          person.authUserId == request.employeeUserId)
        person.id,
  };
  bool requested(String day) =>
      day.compareTo(request.dateFrom) >= 0 &&
      day.compareTo(request.dateTo) <= 0;
  final marks = <String, OwnMark>{};
  for (final day in absences) {
    final kind = absenceKeyOf(day.kind, day.kindCode);
    if (!personIds.contains(day.employeeId) ||
        kind == AbsenceKey.other ||
        yearOf(day.date) != year) {
      continue;
    }
    marks[day.date] = (
      kind: kind,
      inRequest: requested(day.date),
      inSchedule: true,
    );
  }
  final kind = absenceKeyOf(request.kind, request.kindCode);
  for (final day in daysBetween(request.dateFrom, request.dateTo)) {
    if (yearOf(day) != year) continue;
    marks.putIfAbsent(
      day,
      () => (kind: kind, inRequest: true, inSchedule: false),
    );
  }
  return marks;
}

PeerDays peerDays({
  required int? userId,
  required int year,
  required Iterable<SchedulePerson> people,
  required Iterable<AbsenceDay> absences,
  required Iterable<LeaveRequest> requests,
  Set<int>? only,
}) {
  bool counts(int? id) =>
      id != null && id != userId && (only == null || only.contains(id));
  final byPerson = {
    for (final person in people)
      if (counts(person.authUserId)) person.id: person,
  };
  final out = <String, Map<int, PeerDay>>{};
  void add(String day, PeerDay peer) {
    if (yearOf(day) != year ||
        peer.kind == AbsenceKey.remote ||
        peer.kind == AbsenceKey.other) {
      return;
    }
    out.putIfAbsent(day, () => {}).putIfAbsent(peer.userId, () => peer);
  }

  for (final day in absences) {
    final person = byPerson[day.employeeId];
    if (person == null) continue;
    add(day.date, (
      userId: person.authUserId!,
      name: person.name.isEmpty ? day.name : person.name,
      kind: absenceKeyOf(day.kind, day.kindCode),
    ));
  }
  for (final request in requests) {
    final id = request.employeeUserId;
    final booked =
        isAwaitingDecision(request) || request.status == LeaveStatus.approved;
    if (!booked || !counts(id)) continue;
    final peer = (
      userId: id!,
      name: request.employeeName,
      kind: absenceKeyOf(request.kind, request.kindCode),
    );
    for (final day in daysBetween(request.dateFrom, request.dateTo).take(400)) {
      add(day, peer);
    }
  }
  return {
    for (final MapEntry(:key, :value) in out.entries)
      key: value.values.toList()..sort((a, b) => compareNames(a.name, b.name)),
  };
}

List<OwnRun> ownRuns(Map<String, OwnMark> marks) {
  final runs = <OwnRun>[];
  for (final day in marks.keys.toList()..sort()) {
    final mark = marks[day]!;
    final last = runs.lastOrNull;
    final joins =
        last != null &&
        last.range.kind == mark.kind &&
        last.inRequest == mark.inRequest &&
        addDays(last.range.to, 1) == day;
    final range = (
      from: joins ? last.range.from : day,
      to: day,
      kind: mark.kind,
      days: joins ? last.range.days + 1 : 1,
    );
    if (joins) runs.removeLast();
    runs.add((range: range, inRequest: mark.inRequest));
  }
  return runs;
}

List<PeerSummary> summarizePeers(
  PeerDays peers, {
  required String from,
  required String to,
  bool Function(String day)? where,
}) {
  final names = <int, String>{};
  final ranges = <int, List<KindRange>>{};
  for (final day in peers.keys.toList()..sort()) {
    if (day.compareTo(from) < 0 || day.compareTo(to) > 0) continue;
    if (where != null && !where(day)) continue;
    for (final peer in peers[day]!) {
      names[peer.userId] = peer.name;
      final own = ranges.putIfAbsent(peer.userId, () => []);
      final last = own.lastOrNull;
      if (last != null &&
          last.kind == peer.kind &&
          addDays(last.to, 1) == day) {
        own.last = (
          from: last.from,
          to: day,
          kind: last.kind,
          days: last.days + 1,
        );
      } else {
        own.add((from: day, to: day, kind: peer.kind, days: 1));
      }
    }
  }
  return [
    for (final MapEntry(:key, :value) in ranges.entries)
      PeerSummary(key, names[key]!, value),
  ]..sort((a, b) {
    final byDate = a.ranges.first.from.compareTo(b.ranges.first.from);
    return byDate != 0 ? byDate : compareNames(a.name, b.name);
  });
}

DateSpan peerRunAround(PeerDays peers, int userId, String day) {
  bool away(String value) =>
      peers[value]?.any((peer) => peer.userId == userId) ?? false;
  var (from, to) = (day, day);
  while (away(addDays(from, -1))) {
    from = addDays(from, -1);
  }
  while (away(addDays(to, 1))) {
    to = addDays(to, 1);
  }
  return (from: from, to: to);
}

int peerLoad(int count) => switch (count) {
  >= 5 => 4,
  >= 3 => 3,
  _ => count,
};
