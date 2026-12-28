import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/outlook_calendar_event.dart';

void main() {
  test('parses Graph fractional seconds without corrupting the value', () {
    final parsed = OutlookCalendarHelpers.parseDateTime(
      '2024-03-15T10:30:00.0000000',
      'Central Asia Standard Time',
    );
    expect(parsed, isNotNull);
    expect(parsed!.year, 2024);
    expect(parsed.month, 3);
    expect(parsed.day, 15);
    expect(parsed.hour, 10);
    expect(parsed.minute, 30);
  });

  test('indexes timed Outlook events onto the local day', () {
    const ev = OutlookCalendarEvent(
      id: '1',
      subject: 'Call',
      startDateTime: '2024-03-15T10:30:00.0000000',
      startTimeZone: 'Central Asia Standard Time',
      endDateTime: '2024-03-15T11:00:00.0000000',
      endTimeZone: 'Central Asia Standard Time',
    );
    final byDay = OutlookCalendarHelpers.indexByDays(
      [ev],
      [DateTime(2024, 3, 15)],
    );
    expect(byDay['2024-03-15'], isNotEmpty);
    expect(byDay['2024-03-15']!.first.subject, 'Call');
  });

  test('indexes all-day events by start/end date keys', () {
    const ev = OutlookCalendarEvent(
      id: '2',
      subject: 'Offsite',
      isAllDay: true,
      startDate: '2024-03-15',
      endDate: '2024-03-16',
    );
    final byDay = OutlookCalendarHelpers.indexByDays(
      [ev],
      [DateTime(2024, 3, 15), DateTime(2024, 3, 16)],
    );
    expect(byDay['2024-03-15'], isNotEmpty);
    expect(byDay.containsKey('2024-03-16'), isFalse);
  });

  test('an all-day event sent with midnight times stays on its days', () {
    const ev = OutlookCalendarEvent(
      id: '3',
      subject: 'Отпуск',
      isAllDay: true,
      startDateTime: '2024-03-15T00:00:00.0000000',
      startTimeZone: 'UTC',
      endDateTime: '2024-03-17T00:00:00.0000000',
      endTimeZone: 'UTC',
    );
    final byDay = OutlookCalendarHelpers.indexByDays(
      [ev],
      [for (var day = 14; day < 18; day++) DateTime(2024, 3, day)],
    );
    expect(byDay.keys, ['2024-03-15', '2024-03-16']);
    expect(
      OutlookCalendarHelpers.overlapsDay(
        const OutlookCalendarEvent(id: '4', isAllDay: true),
        DateTime(2024, 3, 15),
      ),
      isFalse,
    );
  });
}
