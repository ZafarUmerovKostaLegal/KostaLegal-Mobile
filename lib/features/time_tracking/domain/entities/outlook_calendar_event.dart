import '../timesheet_dates.dart';

class OutlookCalendarEvent {
  const OutlookCalendarEvent({
    required this.id,
    this.subject,
    this.isAllDay = false,
    this.startDateTime,
    this.startDate,
    this.startTimeZone,
    this.endDateTime,
    this.endDate,
    this.endTimeZone,
    this.calendarId,
  });

  final String id;
  final String? subject;
  final bool isAllDay;
  final String? startDateTime;
  final String? startDate;
  final String? startTimeZone;
  final String? endDateTime;
  final String? endDate;
  final String? endTimeZone;
  final String? calendarId;

  bool get usesAllDayDates =>
      isAllDay || (startDate?.trim().isNotEmpty ?? false);

  String get displaySubject {
    final s = subject?.trim() ?? '';
    return s.isEmpty ? 'Событие' : s;
  }
}

class OutlookCalendarItem {
  const OutlookCalendarItem({required this.id, required this.name});
  final String id;
  final String name;
}

abstract final class OutlookCalendarHelpers {
  static const telephoneCallsTaskName = 'Telephone calls';
  static const monthCellCap = 2;

  static DateTime? parseDateTime(String? raw, [String? timeZone]) {
    if (raw == null) return null;
    var value = raw.trim();
    if (value.isEmpty) return null;
    value = value.replaceFirstMapped(
      RegExp(r'(\.\d{3})\d+'),
      (m) => m.group(1)!,
    );
    if (RegExp(r'[zZ]|[+-]\d{2}:\d{2}$').hasMatch(value)) {
      return DateTime.tryParse(value)?.toLocal();
    }
    final tz = (timeZone ?? '').trim();
    if (tz.toUpperCase() == 'UTC') {
      final withZ = value.endsWith('Z') ? value : '${value}Z';
      return DateTime.tryParse(withZ)?.toLocal();
    }
    final normalized = value.contains('T')
        ? value
        : value.replaceFirst(' ', 'T');
    return DateTime.tryParse(normalized);
  }

  static String? _dayKey(String? date, String? dateTime) {
    for (final raw in [date, dateTime]) {
      final value = raw?.trim() ?? '';
      if (value.length >= 10) return value.substring(0, 10);
    }
    return null;
  }

  static bool overlapsDay(OutlookCalendarEvent ev, DateTime day) {
    final dayOnly = TimesheetDates.dateOnly(day);
    if (ev.usesAllDayDates) {
      final start = _dayKey(ev.startDate, ev.startDateTime);
      if (start == null) return false;
      final dayKey = TimesheetDates.ymd(dayOnly);
      final end = _dayKey(ev.endDate, ev.endDateTime);
      if (end != null && end != start) {
        return dayKey.compareTo(start) >= 0 && dayKey.compareTo(end) < 0;
      }
      return dayKey == start;
    }
    final start = parseDateTime(ev.startDateTime, ev.startTimeZone);
    if (start == null) return false;
    final end =
        parseDateTime(ev.endDateTime, ev.endTimeZone) ??
        start.add(const Duration(hours: 1));
    final dayStart = dayOnly;
    final dayEnd = TimesheetDates.addDays(dayOnly, 1);
    return start.isBefore(dayEnd) && end.isAfter(dayStart);
  }

  static int startMs(OutlookCalendarEvent ev) {
    if (ev.usesAllDayDates) {
      final key = _dayKey(ev.startDate, ev.startDateTime);
      if (key == null) return 0;
      final d = TimesheetDates.parseYmd(key);
      return DateTime(d.year, d.month, d.day, 12).millisecondsSinceEpoch;
    }
    return parseDateTime(
          ev.startDateTime,
          ev.startTimeZone,
        )?.millisecondsSinceEpoch ??
        0;
  }

  static String formatStartTime(OutlookCalendarEvent ev) {
    if (ev.usesAllDayDates) return '';
    final s = parseDateTime(ev.startDateTime, ev.startTimeZone);
    if (s == null) return '';
    final hh = s.hour.toString().padLeft(2, '0');
    final mm = s.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static double durationHoursOnDay(OutlookCalendarEvent ev, DateTime day) {
    if (ev.usesAllDayDates) return 0;
    final start = parseDateTime(ev.startDateTime, ev.startTimeZone);
    if (start == null) return 0;
    final end =
        parseDateTime(ev.endDateTime, ev.endTimeZone) ??
        start.add(const Duration(hours: 1));
    final dayStart = TimesheetDates.dateOnly(day);
    final dayEnd = TimesheetDates.addDays(dayStart, 1);
    final clipStart = start.isBefore(dayStart) ? dayStart : start;
    final clipEnd = end.isAfter(dayEnd) ? dayEnd : end;
    if (!clipStart.isBefore(clipEnd)) return 0;
    final hours = clipEnd.difference(clipStart).inMilliseconds / (3600 * 1000);
    if (!hours.isFinite || hours <= 0) return 0;
    if (hours > 8) return 0;
    return (hours * 3600).round() / 3600;
  }

  static String notesDefault(OutlookCalendarEvent ev) {
    final subject = ev.subject?.trim() ?? '';
    if (subject.length >= 5) return subject;
    final time = formatStartTime(ev);
    final base = subject.isEmpty ? 'Событие Outlook' : subject;
    return time.isEmpty ? '$base — календарь' : '$base ($time)';
  }

  static Map<String, List<OutlookCalendarEvent>> indexByDays(
    List<OutlookCalendarEvent> events,
    Iterable<DateTime> days,
  ) {
    final map = <String, List<OutlookCalendarEvent>>{};
    for (final day in days) {
      final key = TimesheetDates.ymd(day);
      final matched = events.where((ev) => overlapsDay(ev, day)).toList()
        ..sort((a, b) => startMs(a).compareTo(startMs(b)));
      if (matched.isNotEmpty) map[key] = matched;
    }
    return map;
  }

  static T? matchTelephoneCallsTask<T>({
    required Iterable<T> tasks,
    required String Function(T) nameOf,
  }) {
    for (final t in tasks) {
      if (nameOf(t).trim().toLowerCase() ==
          telephoneCallsTaskName.toLowerCase()) {
        return t;
      }
    }
    final re = RegExp(r'^telephone\s*calls?$', caseSensitive: false);
    for (final t in tasks) {
      if (re.hasMatch(nameOf(t).trim())) return t;
    }
    return null;
  }
}
