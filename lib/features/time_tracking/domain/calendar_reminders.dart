import 'package:equatable/equatable.dart';

import 'entities/outlook_calendar_event.dart';
import 'timesheet_dates.dart';

const reminderLead = Duration(minutes: 15);
const reminderTail = Duration(minutes: 30);
const reminderSnoozeMinutes = [5, 10, 15, 30, 60];

String snoozeLabel(int minutes) =>
    minutes < 60 ? '$minutes мин' : '${minutes ~/ 60} ч';

class CalendarReminder extends Equatable {
  const CalendarReminder({
    required this.event,
    required this.start,
    required this.allDay,
    required this.timeLabel,
    required this.untilLabel,
  });

  final OutlookCalendarEvent event;
  final DateTime start;
  final bool allDay;
  final String timeLabel;
  final String untilLabel;

  String get id => event.id;
  String get subject => event.displaySubject;

  @override
  List<Object?> get props => [
    id,
    subject,
    start,
    allDay,
    timeLabel,
    untilLabel,
  ];
}

class ReminderMarks extends Equatable {
  const ReminderMarks({
    required this.day,
    this.dismissed = const {},
    this.snoozed = const {},
  });

  final String day;
  final Set<String> dismissed;
  final Map<String, DateTime> snoozed;

  ReminderMarks forDay(DateTime now) {
    final today = TimesheetDates.ymd(now);
    if (day == today) return this;
    final stale = now.subtract(const Duration(days: 1));
    return ReminderMarks(
      day: today,
      snoozed: {
        for (final entry in snoozed.entries)
          if (entry.value.isAfter(stale)) entry.key: entry.value,
      },
    );
  }

  ReminderMarks dismiss(Iterable<String> ids) => ReminderMarks(
    day: day,
    dismissed: {...dismissed, ...ids},
    snoozed: {
      for (final entry in snoozed.entries)
        if (!ids.contains(entry.key)) entry.key: entry.value,
    },
  );

  ReminderMarks snooze(String id, DateTime until) => ReminderMarks(
    day: day,
    dismissed: dismissed,
    snoozed: {...snoozed, id: until},
  );

  @override
  List<Object?> get props => [day, dismissed, snoozed];
}

String reminderUntilLabel(DateTime start, DateTime now) {
  final minutes = (start.difference(now).inSeconds / 60).round();
  if (minutes <= 0) return 'Сейчас';
  if (minutes < 60) return '$minutes мин';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} ч' : '${minutes ~/ 60} ч $rest мин';
}

DateTime? _allDayDate(OutlookCalendarEvent event) {
  final raw = (event.startDate ?? event.startDateTime ?? '').trim();
  return raw.length < 10 ? null : DateTime.tryParse(raw.substring(0, 10));
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool _spansWholeDays(DateTime start, DateTime? end) =>
    end != null &&
    start.hour == 0 &&
    start.minute == 0 &&
    end.hour == 0 &&
    end.minute == 0 &&
    end.difference(start).inHours >= 24;

List<CalendarReminder> buildCalendarReminders(
  Iterable<OutlookCalendarEvent> events, {
  required DateTime now,
  required ReminderMarks marks,
}) {
  final current = marks.forDay(now);
  final result = <CalendarReminder>[];
  final seen = <String>{};
  for (final event in events) {
    if (event.id.isEmpty || current.dismissed.contains(event.id)) continue;
    final parsed = OutlookCalendarHelpers.parseDateTime(
      event.startDateTime,
      event.startTimeZone,
    );
    final allDay =
        event.usesAllDayDates ||
        parsed != null &&
            _spansWholeDays(
              parsed,
              OutlookCalendarHelpers.parseDateTime(
                event.endDateTime,
                event.endTimeZone,
              ),
            );
    final start = event.usesAllDayDates ? _allDayDate(event) : parsed;
    if (start == null) continue;
    final snoozedUntil = current.snoozed[event.id];
    if (snoozedUntil != null && now.isBefore(snoozedUntil)) continue;
    if (allDay) {
      if (!_sameDay(start, now)) continue;
    } else {
      if (start.difference(now) > reminderLead) continue;
      final from = snoozedUntil != null && snoozedUntil.isAfter(start)
          ? snoozedUntil
          : start;
      if (now.difference(from) > reminderTail) continue;
    }
    if (!seen.add(event.id)) continue;
    result.add(
      CalendarReminder(
        event: event,
        start: start,
        allDay: allDay,
        timeLabel: allDay
            ? 'Весь день'
            : OutlookCalendarHelpers.formatStartTime(event),
        untilLabel: allDay ? 'Сегодня' : reminderUntilLabel(start, now),
      ),
    );
  }
  return result..sort((a, b) => a.start.compareTo(b.start));
}

abstract interface class ReminderMarksRepository {
  ReminderMarks? load();
  Future<void> save(ReminderMarks marks);
}
