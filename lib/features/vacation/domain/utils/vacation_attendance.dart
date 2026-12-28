import 'package:equatable/equatable.dart';

import '../../../attendance/domain/entities/attendance_marker.dart';
import '../../../attendance/domain/entities/workday_settings.dart';
import '../entities/vacation_schedule_models.dart';
import 'vacation_logic.dart';

class PassDay extends Equatable {
  const PassDay({
    required this.date,
    required this.late,
    this.minutes,
    this.arrival,
    this.explanation,
  });

  final String date;
  final bool late;
  final int? minutes;
  final String? arrival;
  final String? explanation;

  @override
  List<Object?> get props => [date, late, minutes, arrival, explanation];
}

class PersonAttendance extends Equatable {
  const PersonAttendance({this.days = const [], required this.workday});

  final List<PassDay> days;
  final WorkdaySettings workday;

  int get lateCount => days.where((day) => day.late).length;

  int get missedCount => days.length - lateCount;

  int get lateMinutes => days.fold(0, (sum, day) => sum + (day.minutes ?? 0));

  int? get averageLate =>
      lateCount == 0 ? null : (lateMinutes / lateCount).round();

  @override
  List<Object?> get props => [days, workday];
}

bool _countsIn(AttendanceMarker marker, int year) {
  final date = vacationParseYmd(marker.date);
  return date.year == year && !isWeekendDate(date);
}

String? passClock(DateTime? time) {
  if (time == null) return null;
  final local = time.toLocal();
  return '${'${local.hour}'.padLeft(2, '0')}:'
      '${'${local.minute}'.padLeft(2, '0')}';
}

int? lateMinutesOf(DateTime? arrival, WorkdaySettings workday) {
  if (arrival == null) return null;
  final start = workday.startTime.split(':').map(int.tryParse).toList();
  final norm =
      (start.first ?? 0) * 60 +
      (start.length > 1 ? start[1] ?? 0 : 0) +
      workday.lateMinutes;
  final local = arrival.toLocal();
  final delta = local.hour * 60 + local.minute - norm;
  return delta > 0 ? delta : null;
}

PersonAttendance summarizePasses(
  Iterable<AttendanceMarker> markers, {
  required int userId,
  required int year,
  required WorkdaySettings workday,
}) => PersonAttendance(
  workday: workday,
  days: [
    for (final marker in markers)
      if (marker.userId == userId && _countsIn(marker, year))
        PassDay(
          date: marker.date,
          late: marker.late,
          minutes: marker.late ? lateMinutesOf(marker.arrival, workday) : null,
          arrival: marker.late ? passClock(marker.arrival) : null,
          explanation: marker.explanation,
        ),
  ]..sort((a, b) => b.date.compareTo(a.date)),
);

String lateDuration(int minutes) {
  if (minutes <= 0) return '0 мин';
  final (hours, rest) = (minutes ~/ 60, minutes % 60);
  if (hours == 0) return '$rest мин';
  return rest == 0 ? '$hours ч' : '$hours ч $rest мин';
}

class LateMark extends Equatable {
  const LateMark({
    required this.personId,
    required this.name,
    required this.date,
    this.arrival,
  });

  final int personId;
  final String name;
  final String date;
  final String? arrival;

  @override
  List<Object?> get props => [personId, name, date, arrival];
}

List<LateMark> lateMarks(
  Iterable<AttendanceMarker> markers, {
  required int year,
  required Iterable<SchedulePerson> people,
  required RosterHidden hidden,
  required Set<int> partnerIds,
}) {
  final byUser = {
    for (final person in people)
      if (person.authUserId case final userId?
          when !partnerIds.contains(userId) && !hidden.contains(person))
        userId: person,
  };
  return [
    for (final marker in markers)
      if (marker.late && _countsIn(marker, year))
        if (byUser[marker.userId] case final person?)
          LateMark(
            personId: person.id,
            name: person.name,
            date: marker.date,
            arrival: passClock(marker.arrival),
          ),
  ]..sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.name.compareTo(b.name);
  });
}

List<List<LateMark>> latesInMonth(
  Iterable<LateMark> marks,
  int year,
  int month,
) {
  final prefix = '$year-${'$month'.padLeft(2, '0')}-';
  final byPerson = <int, List<LateMark>>{};
  for (final mark in marks) {
    if (mark.date.startsWith(prefix)) {
      byPerson.putIfAbsent(mark.personId, () => []).add(mark);
    }
  }
  return byPerson.values.toList()..sort((a, b) {
    final byCount = b.length.compareTo(a.length);
    return byCount != 0 ? byCount : a.first.name.compareTo(b.first.name);
  });
}

String latesWord(int count) =>
    '$count ${vacationPlural(count, 'опоздание', 'опоздания', 'опозданий')}';

String lateGroupText(List<LateMark> marks) {
  final first = marks.first;
  final day = formatVacationDate(first.date, withYear: false);
  if (marks.length == 1) {
    return first.arrival == null ? day : '$day · приход ${first.arrival}';
  }
  return '${latesWord(marks.length)} · $day — '
      '${formatVacationDate(marks.last.date, withYear: false)}';
}
