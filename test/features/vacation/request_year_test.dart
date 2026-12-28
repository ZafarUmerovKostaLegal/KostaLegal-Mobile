import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_logic.dart';
import 'package:kosta_legal/features/vacation/domain/utils/year_calendar.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/request_year_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/pages/request_year_page.dart';

import 'vacation_test_support.dart';

AbsenceDay absence(int person, String date, [String kind = 'annual_vacation']) {
  return AbsenceDay(
    employeeId: person,
    name: 'P$person',
    date: date,
    kind: kind,
    kindCode: 0,
  );
}

void main() {
  final people = FakeVacationScheduleRepository().peopleList;

  group('логика', () {
    test('коллеги по команде без самого сотрудника', () {
      expect(teammatesOf(10, const [litigation]), {20, 11});
      expect(teammatesOf(99, const [litigation]), isEmpty);
    });

    test('отметки сотрудника объединяют график и период заявки', () {
      final marks = ownMarks(
        request: leave(from: '2027-03-01', to: '2027-03-03'),
        year: 2027,
        people: people,
        absences: [
          absence(1, '2027-03-02', 'sick_leave'),
          absence(1, '2027-05-10', 'remote_work'),
          absence(1, '2026-05-10'),
          absence(2, '2027-05-11'),
        ],
      );
      expect(marks.keys, {
        '2027-03-01',
        '2027-03-02',
        '2027-03-03',
        '2027-05-10',
      });
      expect(marks['2027-03-02'], (
        kind: AbsenceKey.sick,
        inRequest: true,
        inSchedule: true,
      ));
      expect(marks['2027-03-01']!.inSchedule, isFalse);
      expect(marks['2027-05-10']!.inRequest, isFalse);
      expect(ownRuns(marks).map((run) => (run.range.from, run.range.days)), [
        ('2027-03-01', 1),
        ('2027-03-02', 1),
        ('2027-03-03', 1),
        ('2027-05-10', 1),
      ]);
    });

    test('период через Новый год показывает только дни выбранного года', () {
      Map<String, OwnMark> marks(int year) => ownMarks(
        request: leave(from: '2027-12-30', to: '2028-01-02'),
        year: year,
        people: people,
        absences: const [],
      );
      expect(marks(2027).keys, ['2027-12-30', '2027-12-31']);
      expect(marks(2028).keys, ['2028-01-01', '2028-01-02']);
    });

    test('дни коллег: без удалёнки, отказов, дублей и самого сотрудника', () {
      final peers = peerDays(
        userId: 10,
        year: 2027,
        people: people,
        absences: [
          absence(1, '2027-03-01'),
          absence(2, '2027-03-01', 'sick_leave'),
          absence(2, '2027-03-02', 'remote_work'),
        ],
        requests: [
          leave(
            employeeUserId: 11,
            employeeName: 'Anna Smirnova',
            from: '2027-03-01',
            to: '2027-03-02',
          ),
          leave(
            employeeUserId: 12,
            employeeName: 'Boris Lee',
            status: LeaveStatus.declined,
          ),
          leave(employeeUserId: 10),
        ],
      );
      expect(peers.keys, {'2027-03-01', '2027-03-02'});
      expect(peers['2027-03-01']!.single.kind, AbsenceKey.sick);
      expect(peerRunAround(peers, 11, '2027-03-02'), (
        from: '2027-03-01',
        to: '2027-03-02',
      ));
      final summary = summarizePeers(
        peers,
        from: '2027-01-01',
        to: '2027-12-31',
      ).single;
      expect(summary.days, 2);
      expect(summary.ranges.map((range) => range.kind), [
        AbsenceKey.sick,
        AbsenceKey.annual,
      ]);
      expect(
        peerDays(
          userId: 10,
          year: 2027,
          people: people,
          absences: [absence(2, '2027-03-01')],
          requests: const [],
          only: {20},
        ),
        isEmpty,
      );
    });

    test('степень загрузки дня', () {
      expect([0, 1, 2, 3, 4, 5, 9].map(peerLoad), [0, 1, 2, 3, 3, 4, 4]);
    });
  });

  (RequestYearCubit, FakeVacationRepository, FakeVacationScheduleRepository)
  build() {
    final repo = FakeVacationRepository()
      ..absences = [
        absence(1, '2027-06-07', 'sick_leave'),
        absence(2, '2027-03-02'),
        absence(2, '2027-06-07'),
      ]
      ..all = [
        leave(
          id: 5,
          employeeUserId: 12,
          employeeName: 'Boris Lee',
          from: '2027-03-02',
          to: '2027-03-03',
        ),
      ];
    final schedule = FakeVacationScheduleRepository();
    final cubit = RequestYearCubit(repo, schedule, leave());
    addTearDown(cubit.close);
    return (cubit, repo, schedule);
  }

  group('RequestYearCubit', () {
    test('загружает год, команду и пересечения', () async {
      final (cubit, _, _) = build();
      await cubit.load();
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.month, 3);
      expect(cubit.state.clashDays, 3);
      expect(cubit.state.overlaps.map((person) => person.name), [
        'Anna Smirnova',
        'Boris Lee',
      ]);
      cubit.setOnlyTeam(true);
      expect(cubit.state.monthPeers.single.name, 'Anna Smirnova');
      cubit.toggleKind(AbsenceKey.sick);
      expect(cubit.state.shownMarks.containsKey('2027-06-07'), isFalse);
      cubit.toggleKind(AbsenceKey.annual);
      expect(cubit.state.shownMarks.containsKey('2027-03-01'), isTrue);
      cubit.setMonth(13);
      expect(cubit.state.month, 3);
    });

    test('без команд и чужих заявок показывает график', () async {
      final (cubit, repo, schedule) = build();
      repo.failAll = Exception('нет доступа');
      schedule.failTeams = Exception('нет доступа');
      await cubit.load();
      expect(cubit.state.error, isNull);
      expect(cubit.state.team, isNull);
      expect(cubit.state.everyone.keys, {'2027-03-02', '2027-06-07'});
    });

    test('ошибка графика и повтор', () async {
      final (cubit, _, schedule) = build();
      schedule.failPeople = Exception('сеть');
      await cubit.load();
      expect(cubit.state.error, isNotNull);
      schedule.failPeople = null;
      await cubit.load();
      expect(cubit.state.error, isNull);
      expect(cubit.state.marks, isNotEmpty);
    });

    test(
      'смена года сбрасывает день, возврат выбирает начало заявки',
      () async {
        final (cubit, _, schedule) = build();
        await cubit.load();
        await cubit.setYear(2028);
        expect(cubit.state.day, isNull);
        expect(cubit.state.marks, isEmpty);
        expect(schedule.calls, contains('people:2028'));
        await cubit.setYear(2027);
        expect(cubit.state.day, '2027-03-01');
        expect(cubit.state.marks, isNotEmpty);
      },
    );
  });

  testWidgets(
    'страница показывает день, коллег и пересечения',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 9000);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final (cubit, _, _) = build();
      await cubit.load();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider.value(
            value: cubit,
            child: const RequestYearPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Пересечения: 3 дня'), findsOneWidget);
      expect(find.text('Коллеги на месте'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('year-day-2027-03-02')));
      await tester.pumpAndSettle();
      expect(find.text('Также нет на месте: 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Следующий месяц'));
      await tester.pumpAndSettle();
      expect(find.text('Коллеги в этом месяце на месте'), findsOneWidget);
      await tester.tap(find.byTooltip('Следующий год'));
      await tester.pumpAndSettle();
      expect(find.text('К заявке'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
