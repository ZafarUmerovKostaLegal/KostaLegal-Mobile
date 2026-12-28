import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_marker.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_schedule_models.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_attendance.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_person_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/pages/vacation_page.dart';
import 'package:kosta_legal/features/vacation/presentation/pages/vacation_person_page.dart';
import 'package:kosta_legal/features/vacation/presentation/vacation_env.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../support/fake_file_device.dart';
import '../attendance/attendance_env_support.dart';
import 'vacation_test_support.dart';

AttendanceMarker _mark(
  String date, {
  int user = 11,
  bool late = true,
  int hour = 9,
  int minute = 45,
}) => AttendanceMarker(
  date: date,
  userId: user,
  late: late,
  arrival: late
      ? DateTime.parse(date).add(Duration(hours: hour, minutes: minute))
      : null,
);

final _marks = [
  _mark('2027-03-01'),
  _mark('2027-03-02', hour: 10, minute: 30),
  _mark('2027-03-03', late: false),
  _mark('2027-03-06'),
  _mark('2027-03-01', user: 20),
];

void main() {
  test('summary skips weekends, other people and other years', () {
    final summary = summarizePasses(
      [..._marks, _mark('2026-03-02')],
      userId: 11,
      year: 2027,
      workday: FakeMarkers().settings,
    );
    expect((summary.lateCount, summary.missedCount), (2, 1));
    expect((summary.lateMinutes, summary.averageLate), (105, 53));
    expect(summary.days.first.date, '2027-03-03');
    expect(lateDuration(105), '1 ч 45 мин');
    expect(lateDuration(60), '1 ч');
    expect(lateMinutesOf(DateTime(2027, 3, 1, 9, 15), summary.workday), null);
  });

  test('calendar marks keep only visible schedule people', () {
    const people = [
      SchedulePerson(id: 2, name: 'Anna', authUserId: 11),
      SchedulePerson(id: 3, name: 'Olga', authUserId: 20),
      SchedulePerson(id: 4, name: 'Hidden', authUserId: 12),
    ];
    final marks = lateMarks(
      [..._marks, _mark('2027-03-01', user: 12)],
      year: 2027,
      people: people,
      hidden: const RosterHidden(userIds: {12}),
      partnerIds: {20},
    );
    expect(marks.map((m) => (m.name, m.date)), [
      ('Anna', '2027-03-01'),
      ('Anna', '2027-03-02'),
    ]);
    final group = latesInMonth(marks, 2027, 3).single;
    expect(lateGroupText(group), startsWith('2 опоздания · '));
    expect(lateGroupText([group.first]), contains('приход 09:45'));
    expect(latesInMonth(marks, 2027, 4), isEmpty);
  });

  test('person card loads passes up to today and after linking', () async {
    final attendance = FakeMarkers()..list = _marks;
    final cubit = VacationPersonCubit(
      schedule: FakeVacationScheduleRepository(),
      personId: 2,
      year: 2027,
      attendance: attendance,
      now: () => DateTime(2027, 3, 5),
    );
    addTearDown(cubit.close);
    await cubit.load();
    await pumpEventQueue();
    expect(attendance.calls, ['2027-01-01:2027-03-05:11']);
    expect(cubit.state.passes?.lateCount, 2);

    await cubit.link(null);
    expect(cubit.state.passes, isNull);

    attendance.fail = const ServerException('Сервис недоступен');
    await cubit.link(const StaffOption(userId: 20, name: 'Olga'));
    expect(cubit.state.passesError, 'Сервис недоступен');

    attendance
      ..fail = null
      ..failWorkday = StateError('x');
    await cubit.loadPasses();
    expect(cubit.state.passes?.lateCount, 1);
    expect(cubit.state.passesError, isNull);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('person page and calendar show lates on $platform', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(1080, 6000)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final repository = FakeVacationRepository();
      final schedule = FakeVacationScheduleRepository();
      final attendance = FakeMarkers()..list = _marks;
      final env = VacationEnv(
        repository: repository,
        schedule: schedule,
        attendance: attendance,
        device: FakeFileDevice(),
      );
      final person = VacationPersonCubit(
        schedule: schedule,
        personId: 2,
        year: 2027,
        attendance: attendance,
        now: () => DateTime(2027, 3, 5),
      );
      addTearDown(person.close);
      await person.load();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider.value(
            value: person,
            child: VacationPersonPage(env: env, name: 'Anna'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Всего 1 ч 45 мин · в среднем 53 мин'), findsOneWidget);
      await tester.tap(find.text('Показать дни (3)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('опоздание 1 ч 15 мин'), findsOneWidget);
      expect(find.text('Приход 10:30'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final cubit = VacationCubit(
        repository: repository,
        schedule: schedule,
        attendance: attendance,
        viewer: officeManager,
        now: () => DateTime(2027, 3, 5),
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.light,
          home: Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: VacationPage(env: env),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final before = attendance.calls.length;
      await tester.tap(find.text('Календарь'));
      await tester.pumpAndSettle();
      expect(attendance.calls.skip(before), ['2027-01-01:2027-03-05:null']);
      expect(find.text('Опоздания в марте · 2'), findsOneWidget);
      await tester.tap(find.text('Anna Smirnova'));
      await tester.pumpAndSettle();
      expect(find.text('Опоздание · приход 10:30'), findsOneWidget);
      Navigator.of(tester.element(find.text('Опоздания · 1'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Скрыть опоздания'));
      await tester.pumpAndSettle();
      expect(find.text('Опоздания в марте · 2'), findsNothing);
      expect(find.text('Показать опоздания'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(platform));
  }

  test('employees without schedule rights do not request lates', () async {
    final attendance = FakeMarkers();
    final cubit = VacationCubit(
      repository: FakeVacationRepository(),
      schedule: FakeVacationScheduleRepository(),
      attendance: attendance,
      viewer: employee,
      now: () => DateTime(2027, 3, 5),
    );
    addTearDown(cubit.close);
    await cubit.showLates();
    expect(attendance.calls, isEmpty);
  });
}
