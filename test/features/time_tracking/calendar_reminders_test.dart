import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/reminder_marks_store.dart';
import 'package:kosta_legal/features/time_tracking/domain/calendar_reminders.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/outlook_calendar_event.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/outlook_calendar_repository.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/calendar_reminder_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/calendar_reminder_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 12, 28, 10);
const _empty = ReminderMarks(day: '2026-12-28');

OutlookCalendarEvent _event(String id, Duration from, {String? subject}) {
  final start = _now.add(from);
  return OutlookCalendarEvent(
    id: id,
    subject: subject ?? 'Встреча $id',
    startDateTime: start.toUtc().toIso8601String(),
    endDateTime: start.add(const Duration(hours: 1)).toUtc().toIso8601String(),
    startTimeZone: 'UTC',
    endTimeZone: 'UTC',
  );
}

class _Calendar implements OutlookCalendarRepository {
  List<OutlookCalendarEvent> events = [];
  bool connected = true;
  bool fails = false;
  int calls = 0;

  @override
  Future<bool> getConnected() async {
    calls++;
    if (fails) throw StateError('offline');
    return connected;
  }

  @override
  Future<List<OutlookCalendarEvent>> listEvents({
    required String startIso,
    required String endIso,
    String? calendarId,
  }) async => events;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ReminderMarksStore> _store() async {
  SharedPreferences.setMockInitialValues({});
  return ReminderMarksStore(await SharedPreferences.getInstance());
}

void main() {
  test('reminds from 15 minutes before until 30 minutes after the start', () {
    final result = buildCalendarReminders(
      [
        _event('late', const Duration(minutes: 16)),
        _event('soon', const Duration(minutes: 15)),
        _event('going', const Duration(minutes: -30)),
        _event('past', const Duration(minutes: -31)),
      ],
      now: _now,
      marks: _empty,
    );
    expect([for (final r in result) r.id], ['going', 'soon']);
    expect(result.first.untilLabel, 'Сейчас');
    expect(result.last.untilLabel, '15 мин');
    expect(result.last.timeLabel, '10:15');
  });

  test('an all-day event is shown on its own date only', () {
    OutlookCalendarEvent day(String id, String from, String to) =>
        OutlookCalendarEvent(
          id: id,
          isAllDay: true,
          startDateTime: '${from}T00:00:00.0000000',
          startTimeZone: 'UTC',
          endDateTime: '${to}T00:00:00.0000000',
          endTimeZone: 'UTC',
        );
    final result = buildCalendarReminders(
      [
        day('today', '2026-12-28', '2026-12-29'),
        day('tomorrow', '2026-12-29', '2026-12-30'),
      ],
      now: _now,
      marks: _empty,
    );
    expect(result.single.id, 'today');
    expect(result.single.timeLabel, 'Весь день');
    expect(result.single.untilLabel, 'Сегодня');
  });

  test('a snoozed reminder comes back even long after the start', () {
    final event = _event('a', const Duration(minutes: 10));
    final marks = _empty.snooze('a', _now.add(const Duration(minutes: 60)));
    List<CalendarReminder> at(int minutes) => buildCalendarReminders(
      [event],
      now: _now.add(Duration(minutes: minutes)),
      marks: marks,
    );
    expect(at(59), isEmpty);
    expect(at(60).single.id, 'a');
    expect(at(91), isEmpty);
  });

  test('marks survive a restart and dismissals end with the day', () async {
    final store = await _store();
    expect(store.load(), isNull);
    final marks = _empty
        .dismiss(['a'])
        .snooze('b', _now.add(const Duration(minutes: 5)));
    await store.save(marks);
    expect(store.load(), marks);
    expect(marks.forDay(_now), same(marks));
    final next = marks.forDay(_now.add(const Duration(days: 1)));
    expect(next.dismissed, isEmpty);
    expect(next.snoozed.keys, ['b']);
    expect(marks.forDay(_now.add(const Duration(days: 3))).snoozed, isEmpty);
  });

  test('polls every five minutes and slows down on errors', () async {
    var now = _now;
    final calendar = _Calendar()
      ..events = [_event('a', const Duration(minutes: 20))];
    final cubit = CalendarReminderCubit(
      calendar: calendar,
      marks: await _store(),
      now: () => now,
    )..start();
    await cubit.tick();
    expect(calendar.calls, 1);
    expect(cubit.state, isEmpty);
    now = _now.add(const Duration(minutes: 5));
    calendar.fails = true;
    await cubit.tick();
    expect(calendar.calls, 2);
    expect(cubit.state.single.untilLabel, '15 мин');
    now = _now.add(const Duration(minutes: 14));
    await cubit.tick();
    expect(calendar.calls, 2);
    now = _now.add(const Duration(minutes: 15));
    calendar
      ..fails = false
      ..connected = false;
    await cubit.tick();
    expect(calendar.calls, 3);
    expect(cubit.state, isEmpty);
    await cubit.close();
  });

  testWidgets(
    'the card snoozes, dismisses and opens the time entry',
    (tester) async {
      final calendar = _Calendar()
        ..events = [
          _event('a', const Duration(minutes: 5), subject: 'Звонок клиенту'),
          _event('b', const Duration(minutes: 9), subject: 'Планёрка'),
        ];
      final cubit = CalendarReminderCubit(
        calendar: calendar,
        marks: await _store(),
        now: () => _now,
      );
      addTearDown(cubit.close);
      final navigator = GlobalKey<NavigatorState>();
      final added = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          builder: (context, child) => Stack(
            children: [
              child!,
              CalendarReminderOverlay(
                cubit: cubit,
                navigator: navigator,
                onAddTime: (r) => added.add(r.id),
              ),
            ],
          ),
          home: const Scaffold(),
        ),
      );
      cubit.start();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Звонок клиенту'), findsOneWidget);
      expect(find.text('9 мин'), findsOneWidget);

      await tester.tap(find.text('Отложить').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Через 1 ч'));
      await tester.pumpAndSettle();
      expect(find.text('Звонок клиенту'), findsNothing);
      expect(find.text('Прекратить'), findsOneWidget);

      await tester.tap(find.text('Добавить время'));
      await tester.pumpAndSettle();
      expect(added, ['b']);
      expect(find.text('Напоминания'), findsNothing);
      expect(tester.takeException(), isNull);
      cubit.stop();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
