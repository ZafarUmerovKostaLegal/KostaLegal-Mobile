library;

import '../../../../core/auth/org_roles.dart';
import '../entities/attendance_row.dart';
import '../entities/attendance_status.dart';
import '../entities/daily_attendance_report.dart';

String toYmd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime parseYmd(String value) {
  final parts = value.split('-').map(int.tryParse).toList();
  int at(int i, int fallback) =>
      i < parts.length ? parts[i] ?? fallback : fallback;
  return DateTime(at(0, 1970), at(1, 1), at(2, 1));
}

String todayIsoDate() => toYmd(DateTime.now());

String shiftYmd(String ymd, int days) {
  final d = parseYmd(ymd);
  return toYmd(DateTime(d.year, d.month, d.day + days));
}

bool isWeekendYmd(String ymd) => parseYmd(ymd).weekday >= DateTime.saturday;

DateTime _monday(DateTime d) =>
    DateTime(d.year, d.month, d.day - d.weekday + 1);

List<String> weekDays(String anchor) {
  final monday = _monday(parseYmd(anchor));
  return [
    for (var i = 0; i < 7; i++)
      toYmd(DateTime(monday.year, monday.month, monday.day + i)),
  ];
}

List<String> daysInclusive(String from, String to) {
  final out = <String>[];
  var cur = parseYmd(from);
  final end = parseYmd(to);
  while (!cur.isAfter(end)) {
    out.add(toYmd(cur));
    cur = DateTime(cur.year, cur.month, cur.day + 1);
  }
  return out;
}

enum AttendanceQuickPeriod {
  today('Сегодня'),
  week('Неделя'),
  month('Месяц'),
  prevMonth('Прошлый месяц');

  const AttendanceQuickPeriod(this.label);
  final String label;

  (String, String) range(String todayYmd) {
    final now = parseYmd(todayYmd);
    switch (this) {
      case today:
        return (todayYmd, todayYmd);
      case week:
        final monday = _monday(now);
        return (
          toYmd(monday),
          toYmd(DateTime(monday.year, monday.month, monday.day + 6)),
        );
      case month:
        return (
          toYmd(DateTime(now.year, now.month)),
          toYmd(DateTime(now.year, now.month + 1, 0)),
        );
      case prevMonth:
        return (
          toYmd(DateTime(now.year, now.month - 1)),
          toYmd(DateTime(now.year, now.month, 0)),
        );
    }
  }

  static AttendanceQuickPeriod? match(String from, String to, String today) {
    for (final p in values) {
      final (f, t) = p.range(today);
      if (f == from && t == to) return p;
    }
    return null;
  }
}

const _months = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];
const _monthsShort = [
  'янв.',
  'февр.',
  'мар.',
  'апр.',
  'мая',
  'июн.',
  'июл.',
  'авг.',
  'сент.',
  'окт.',
  'нояб.',
  'дек.',
];
const _weekdays = [
  'Понедельник',
  'Вторник',
  'Среда',
  'Четверг',
  'Пятница',
  'Суббота',
  'Воскресенье',
];
const _weekdaysShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

String weekdayShort(String ymd) => _weekdaysShort[parseYmd(ymd).weekday - 1];

String formatDayHeading(String ymd) {
  final d = parseYmd(ymd);
  return '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';
}

String formatDayGroup(String ymd) {
  final d = parseYmd(ymd);
  return '${_weekdaysShort[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
}

String formatPeriodHeading(String from, String to) {
  final a = parseYmd(from);
  final b = parseYmd(to);
  final left = a.year == b.year
      ? '${a.day} ${_monthsShort[a.month - 1]}'
      : '${a.day} ${_monthsShort[a.month - 1]} ${a.year}';
  return '$left — ${b.day} ${_monthsShort[b.month - 1]} ${b.year}';
}

String formatShortDate(DateTime? value) {
  if (value == null) return '—';
  final d = value.toLocal();
  return '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';
}

String formatAttendanceTime(DateTime? time) {
  if (time == null) return '—';
  final local = time.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String formatWorked(Duration? d) {
  if (d == null || d.isNegative) return '—';
  final minutes = d.inMinutes;
  return '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}';
}

String formatWorkedLong(Duration d) {
  final minutes = d.inMinutes;
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m мин';
  return m == 0 ? '$h ч' : '$h ч $m мин';
}

String formatMinuteOfDay(double? minutes) {
  if (minutes == null || !minutes.isFinite) return '—';
  final m = minutes.round();
  return '${(m ~/ 60).toString().padLeft(2, '0')}:'
      '${(m % 60).toString().padLeft(2, '0')}';
}

String plural(int n, String one, String few, String many) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return one;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 10 || mod100 >= 20)) return few;
  return many;
}

AttendanceStatus statusOf(AttendanceRow row) =>
    row.status ??
    (row.firstTime == null
        ? AttendanceStatus.absent
        : AttendanceStatus.presentOnTime);

bool isEmployeeRow(AttendanceRow row) =>
    !isPartnerOrgRole(row.role, row.position ?? row.department);

String personKeyOf(AttendanceRow row) {
  final camera = (row.cameraEmployeeNo ?? '').trim();
  if (camera.isNotEmpty) return 'c:$camera';
  if (row.appUserId != null) return 'u:${row.appUserId}';
  return 'n:${row.name.trim().toLowerCase()}';
}

List<AttendanceRow> relevantPeriodRows(List<AttendanceRow> rows, String today) {
  return [
    for (final row in rows)
      if (row.date.compareTo(today) <= 0 &&
          !(statusOf(row) == AttendanceStatus.absent && isWeekendYmd(row.date)))
        row,
  ];
}

class WorkedTime {
  const WorkedTime(this.duration, {this.ongoing = false, this.noExit = false});

  final Duration? duration;

  final bool ongoing;

  final bool noExit;
}

WorkedTime workedTime(AttendanceRow row, DateTime now) {
  final first = row.firstTime;
  if (first == null) return const WorkedTime(null);
  final last = row.lastTime;
  if (last != null && last.isAfter(first)) {
    return WorkedTime(last.difference(first));
  }
  if (row.date == toYmd(now) && now.isAfter(first)) {
    return WorkedTime(now.difference(first), ongoing: true);
  }
  return const WorkedTime(null, noExit: true);
}

int _rank(AttendanceStatus s) => switch (s) {
  AttendanceStatus.late => 0,
  AttendanceStatus.absent => 1,
  AttendanceStatus.presentOnTime => 2,
};

List<AttendanceRow> sortAttendanceRows(List<AttendanceRow> rows) {
  return [...rows]..sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    if (byDate != 0) return byDate;
    final byStatus = _rank(statusOf(a)) - _rank(statusOf(b));
    if (byStatus != 0) return byStatus;
    final ta = a.firstTime?.millisecondsSinceEpoch;
    final tb = b.firstTime?.millisecondsSinceEpoch;
    if (ta != tb) {
      if (ta == null) return 1;
      if (tb == null) return -1;
      return ta.compareTo(tb);
    }
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
}

DateTime? earliestArrival(Iterable<AttendanceRow> rows) {
  DateTime? min;
  for (final row in rows) {
    final t = row.firstTime;
    if (t == null || statusOf(row) == AttendanceStatus.absent) continue;
    if (min == null || t.isBefore(min)) min = t;
  }
  return min;
}

class AttendanceEmployee {
  const AttendanceEmployee({
    required this.key,
    required this.name,
    this.subtitle = '',
  });

  final String key;
  final String name;
  final String subtitle;

  @override
  bool operator ==(Object other) =>
      other is AttendanceEmployee &&
      other.key == key &&
      other.name == name &&
      other.subtitle == subtitle;

  @override
  int get hashCode => Object.hash(key, name, subtitle);
}

List<AttendanceEmployee> mergeEmployees(
  List<AttendanceEmployee> previous,
  Iterable<AttendanceRow> rows,
) {
  final byKey = {for (final e in previous) e.key: e};
  for (final row in rows) {
    final key = personKeyOf(row);
    if (key.startsWith('n:')) continue;
    byKey[key] = AttendanceEmployee(
      key: key,
      name: row.name,
      subtitle: row.department,
    );
  }
  return byKey.values.toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

class EmployeePeriodSummary {
  const EmployeePeriodSummary({
    required this.key,
    required this.name,
    required this.subtitle,
    required this.days,
    required this.present,
    required this.onTime,
    required this.late,
    required this.absent,
    required this.noExit,
    required this.worked,
    required this.avgArrival,
    required this.avgDeparture,
    this.latestArrival,
  });

  final String key;
  final String name;
  final String subtitle;
  final int days;
  final int present;
  final int onTime;
  final int late;
  final int absent;
  final int noExit;
  final Duration worked;

  final double? avgArrival;
  final double? avgDeparture;
  final int? latestArrival;

  int get issues => late + absent;
}

int _minuteOfDay(DateTime? t) {
  final l = t!.toLocal();
  return l.hour * 60 + l.minute;
}

List<EmployeePeriodSummary> summarizeByEmployee(
  List<AttendanceRow> rows,
  DateTime now,
) {
  final groups = <String, List<AttendanceRow>>{};
  for (final row in rows) {
    groups.putIfAbsent(personKeyOf(row), () => []).add(row);
  }
  double? avg(List<int> v) =>
      v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;

  final out = <EmployeePeriodSummary>[];
  groups.forEach((key, list) {
    var present = 0, late = 0, absent = 0, noExit = 0;
    var worked = Duration.zero;
    final arrivals = <int>[];
    final departures = <int>[];
    for (final row in list) {
      final status = statusOf(row);
      if (status == AttendanceStatus.absent) {
        absent++;
        continue;
      }
      present++;
      if (status == AttendanceStatus.late) late++;
      if (row.firstTime != null) arrivals.add(_minuteOfDay(row.firstTime));
      final w = workedTime(row, now);
      if (w.noExit) noExit++;
      if (w.duration != null) worked += w.duration!;
      if (!w.ongoing && !w.noExit && row.lastTime != null) {
        departures.add(_minuteOfDay(row.lastTime));
      }
    }
    final first = list.first;
    out.add(
      EmployeePeriodSummary(
        key: key,
        name: first.name,
        subtitle: first.department,
        days: list.length,
        present: present,
        onTime: present - late,
        late: late,
        absent: absent,
        noExit: noExit,
        worked: worked,
        avgArrival: avg(arrivals),
        avgDeparture: avg(departures),
        latestArrival: arrivals.isEmpty
            ? null
            : arrivals.reduce((a, b) => a > b ? a : b),
      ),
    );
  });
  out.sort((a, b) {
    final d = b.issues - a.issues;
    return d != 0 ? d : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return out;
}

List<String> _idVariants(String? raw) {
  final emp = (raw ?? '').trim();
  if (emp.isEmpty) return const [];
  final keys = <String>{emp};
  if (RegExp(r'^\d+$').hasMatch(emp)) {
    final stripped = emp.replaceFirst(RegExp(r'^0+'), '');
    final base = stripped.isEmpty ? '0' : stripped;
    keys.add(base);
    for (final width in [2, 3, 4, 5, 6]) {
      keys.add(base.padLeft(width, '0'));
    }
  }
  return keys.toList();
}

String _nameKey(String? v) =>
    (v ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

List<AttendanceRow> applyLivePunches({
  required List<AttendanceRow> rows,
  required List<AttendanceRecord> records,
  required String day,
  String? workdayStart,
  int lateThresholdMinutes = 0,
}) {
  final punches = <String, (DateTime, DateTime)>{};
  void touch(String key, DateTime t) {
    final prev = punches[key];
    if (prev == null) {
      punches[key] = (t, t);
    } else {
      punches[key] = (
        t.isBefore(prev.$1) ? t : prev.$1,
        t.isAfter(prev.$2) ? t : prev.$2,
      );
    }
  }

  for (final rec in records) {
    final t = rec.time;
    if (t == null || toYmd(t.toLocal()) != day) continue;
    for (final id in _idVariants(rec.personId)) {
      touch('id:$id', t);
    }
    final name = _nameKey(rec.name);
    if (name.isNotEmpty && name != '-') touch('name:$name', t);
  }
  if (punches.isEmpty) return rows;

  final start = (workdayStart ?? '10:00').split(':').map(int.tryParse).toList();
  final dayDate = parseYmd(day);
  final border = DateTime(
    dayDate.year,
    dayDate.month,
    dayDate.day,
    start.isNotEmpty ? start[0] ?? 10 : 10,
    (start.length > 1 ? start[1] ?? 0 : 0) + lateThresholdMinutes,
  );

  return [
    for (final row in rows)
      if (row.firstTime != null)
        row
      else
        () {
          (DateTime, DateTime)? punch;
          for (final id in _idVariants(row.cameraEmployeeNo)) {
            punch = punches['id:$id'];
            if (punch != null) break;
          }
          if (punch == null) {
            for (final raw in [row.name, row.email]) {
              final key = _nameKey(raw);
              if (key.isEmpty) continue;
              punch = punches['name:$key'];
              if (punch != null) break;
            }
          }
          if (punch == null) return row;
          final (first, last) = punch;
          return row.copyWith(
            firstTime: first,
            lastTime: last.isAfter(first) ? last : null,
            status: first.toLocal().isAfter(border)
                ? AttendanceStatus.late
                : AttendanceStatus.presentOnTime,
          );
        }(),
  ];
}
