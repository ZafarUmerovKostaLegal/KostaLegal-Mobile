import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_schedule_models.dart';
import 'package:kosta_legal/features/vacation/domain/utils/leave_filters.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_access.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_analytics.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_logic.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_overlap.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_staff.dart';

import 'vacation_test_support.dart';

VacationViewer _viewer(String role, {bool? manage, int id = 1}) =>
    VacationViewer(
      id: id,
      email: 'u@example.com',
      name: 'U',
      role: role,
      permissions: {'vacation_can_manage_schedule': ?manage},
    );

AbsenceDay _day(int person, String date, [String kind = 'annual_vacation']) =>
    AbsenceDay(
      employeeId: person,
      name: 'Человек $person',
      date: date,
      kind: kind,
      kindCode: 0,
    );

void main() {
  group('права', () {
    test('кто и за кого подаёт', () {
      final cases = {
        'Главный администратор': (true, true, true),
        'Администратор': (true, true, true),
        'Партнер': (true, true, true),
        'Офис менеджер': (false, true, true),
        'Офис-менеджер': (false, true, true),
        'Юрист': (false, false, false),
      };
      for (final MapEntry(key: role, value: expected) in cases.entries) {
        final viewer = _viewer(role);
        expect(
          (
            canFileAnyLength(viewer),
            canFileForAny(viewer),
            canManageSchedule(viewer),
          ),
          expected,
          reason: role,
        );
      }
    });

    test('право из профиля важнее роли', () {
      final accountant = _viewer('Бухгалтер', manage: true);
      expect(canManageSchedule(accountant), isTrue);
      expect(canFileForStaff(accountant), isTrue);
      expect(canFileForAny(accountant), isFalse);
      expect(canManageSchedule(_viewer('Партнер', manage: false)), isFalse);
    });

    test('отзывают сотрудник, подавший и ответственный за график', () {
      final filed = leave(filedByUserId: 5);
      expect(canWithdrawLeave(filed, _viewer('Юрист', id: 10)), isTrue);
      expect(canWithdrawLeave(filed, _viewer('Юрист', id: 5)), isTrue);
      expect(canWithdrawLeave(filed, _viewer('Офис менеджер')), isTrue);
      expect(canWithdrawLeave(filed, _viewer('Юрист')), isFalse);
      expect(canWithdrawLeave(leave(), _viewer('Офис менеджер')), isFalse);
      expect(
        canCancelApprovedLeave(
          leave(status: LeaveStatus.approved),
          _viewer('Юрист', id: 10),
        ),
        isTrue,
      );
    });

    test('удаляют партнёр всегда, автор — только закрытую', () {
      expect(canDeleteLeave(leave(), partner), isTrue);
      expect(canDeleteLeave(leave(), employee), isFalse);
      for (final status in [LeaveStatus.declined, LeaveStatus.cancelled]) {
        expect(canDeleteLeave(leave(status: status), employee), isTrue);
      }
      expect(
        canDeleteLeave(leave(status: LeaveStatus.approved), employee),
        isFalse,
      );
    });
  });

  group('проверка заявки', () {
    String? check({bool anyLength = false, bool missing = false, String? to}) =>
        validateLeaveDraft(
          kind: 'annual_vacation',
          dateFrom: '2027-03-01',
          dateTo: to ?? '2027-03-10',
          partnerUserId: 20,
          balance: balance,
          anyLength: anyLength,
          employeeMissing: missing,
        );

    test('правило 14 дней не действует при подаче за другого', () {
      expect(check(), contains('Дробный ежегодный отпуск'));
      expect(check(anyLength: true), isNull);
    });

    test('остаток действует всегда', () {
      expect(
        check(anyLength: true, to: '2027-04-10'),
        contains('Недостаточно дней'),
      );
    });

    test('нужен сотрудник', () {
      expect(check(missing: true), startsWith('Выберите сотрудника'));
    });
  });

  test('список сотрудников по командам', () {
    const people = [
      SchedulePerson(id: 1, name: 'Борис', authUserId: 10),
      SchedulePerson(id: 2, name: 'Анна', authUserId: 11),
      SchedulePerson(id: 3, name: 'Завхоз Алёна'),
    ];
    final groups = groupStaff(people, const [
      VacationTeam(id: 'x', name: 'Пустая', memberIds: {99}),
      litigation,
    ]);
    expect(groups.map((group) => group.name), ['Litigation', noTeamName]);
    expect(groups.first.people.map((person) => person.name), ['Анна', 'Борис']);
    expect(
      groupStaff(people, const [], query: 'алена').single.people.single.id,
      3,
    );
  });

  test('скрытие по пользователю и по строке графика', () {
    const roster = RosterHidden(userIds: {10}, personIds: {1, 3});
    expect(
      roster.contains(const SchedulePerson(id: 9, name: '', authUserId: 10)),
      isTrue,
    );
    expect(
      roster.contains(const SchedulePerson(id: 1, name: '', authUserId: 11)),
      isFalse,
    );
    expect(roster.contains(const SchedulePerson(id: 3, name: '')), isTrue);
  });

  test('имя файла заявления', () {
    const document = LeaveDocument(
      requestId: 1,
      from: '2026-05-01',
      to: '2026-05-02',
      kind: '',
      signed: true,
    );
    expect(
      leaveDocumentFileName(document),
      'Заявление 2026-05-01—2026-05-02 (подписано).pdf',
    );
  });

  group('фильтры заявок', () {
    final requests = [
      leave(id: 1, from: '2026-12-20', to: '2027-01-10'),
      leave(
        id: 2,
        kind: 'sick_leave',
        from: '2027-03-01',
        to: '2027-03-02',
        partnerUserId: 21,
        partnerName: 'Alex',
      ),
    ];

    test('варианты', () {
      final options = leaveFilterOptions(requests);
      expect(options.kinds, ['annual_vacation', 'sick_leave']);
      expect(options.partners, [('21', 'Alex'), ('20', 'Olga Partner')]);
      expect(options.months, ['2027-03', '2027-01', '2026-12']);
      expect(leaveMonthLabel('2027-01'), 'Январь 2027');
    });

    test('отбор и порядок', () {
      List<int> ids(LeaveFilters filters) => [
        for (final request in filterLeaves(requests.reversed, filters))
          request.id,
      ];
      expect(ids(const LeaveFilters()), [2, 1]);
      expect(ids(const LeaveFilters(sort: LeaveSort.start)), [1, 2]);
      expect(ids(const LeaveFilters(month: '2027-01')), [1]);
      expect(ids(const LeaveFilters(partner: '21')), [2]);
      expect(ids(const LeaveFilters(kind: 'annual_vacation')), [1]);
      expect(const LeaveFilters(month: 'x', sort: LeaveSort.start).count, 2);
    });
  });

  group('пересечение с командой', () {
    const people = [
      SchedulePerson(id: 5, name: 'Анна Иванова', authUserId: 11),
      SchedulePerson(id: 8, name: 'Я', authUserId: 10),
      SchedulePerson(id: 9, name: 'Чужой', authUserId: 99),
    ];
    String? warn({
      List<AbsenceDay> days = const [],
      List<LeaveRequest> requests = const [],
      List<VacationTeam> teams = const [litigation],
    }) => teamOverlapWarning(
      userId: 10,
      from: '2026-09-12',
      to: '2026-09-14',
      teams: teams,
      people: people,
      absences: days,
      requests: requests,
    );

    test('дни отпуска склеиваются в период', () {
      expect(
        warn(
          days: [
            _day(5, '2026-09-11'),
            _day(5, '2026-09-12'),
            _day(5, '2026-09-13'),
          ],
        ),
        'В команде «Litigation» на эти даты уже забронирован отпуск: '
        'Анна Иванова (11–13 сентября 2026).',
      );
    });

    test('другой вид, чужие и сам заявитель не считаются', () {
      expect(
        warn(
          days: [
            _day(5, '2026-09-12', 'sick_leave'),
            _day(8, '2026-09-12'),
            _day(9, '2026-09-12'),
          ],
        ),
        isNull,
      );
      expect(warn(days: [_day(5, '2026-09-12')], teams: const []), isNull);
    });

    test('заявки: согласуемые считаются, отклонённые нет', () {
      LeaveRequest booked(LeaveStatus status) => leave(
        status: status,
        employeeUserId: 11,
        employeeName: 'Анна Иванова',
        from: '2026-09-11',
        to: '2026-09-15',
      );
      expect(
        warn(requests: [booked(LeaveStatus.pending)]),
        contains('Анна Иванова'),
      );
      expect(warn(requests: [booked(LeaveStatus.declined)]), isNull);
    });

    test('больше трёх человек сворачивается', () {
      final text = warn(
        teams: const [
          VacationTeam(id: 'a', name: 'A', memberIds: {10, 1, 2, 3, 4, 5}),
        ],
        requests: [
          for (var id = 1; id <= 5; id++)
            leave(
              id: id,
              employeeUserId: id,
              employeeName: 'P$id',
              from: '2026-09-12',
              to: '2026-09-12',
            ),
        ],
      );
      expect(text, endsWith('P3 (12 сентября 2026) и ещё 2.'));
    });
  });

  group('анализ отпусков', () {
    const anna = SchedulePerson(id: 1, name: 'Анна', authUserId: 10);
    const boris = SchedulePerson(id: 2, name: 'Борис', authUserId: 11);
    VacationReport build(
      List<AbsenceDay> days, {
      List<SchedulePerson> people = const [anna],
      List<LeaveRequest> requests = const [],
      String today = '2026-09-01',
    }) => buildVacationReport(
      year: 2026,
      today: today,
      people: people,
      teams: const [litigation],
      absences: days,
      requests: requests,
    );
    List<AbsenceDay> span(int from, int to) => [
      for (var day = from; day <= to; day++)
        _day(1, '2026-09-${'$day'.padLeft(2, '0')}'),
    ];

    test('рабочие дни, конфликт и свободные недели', () {
      final report = build(
        [
          _day(1, '2026-09-05'),
          ...span(7, 11),
          _day(2, '2026-09-07', 'sick_leave'),
        ],
        people: const [anna, boris],
      );
      expect(report.vacationDays, 5);
      expect(report.sickDays, 1);
      expect(report.withoutVacation, 1);
      expect(report.averageVacation, 2.5);
      final conflict = report.conflicts.single;
      expect(
        (conflict.team, conflict.from, conflict.to),
        ('Litigation', '2026-09-07', '2026-09-07'),
      );
      expect((conflict.away, conflict.size), (2, 2));
      expect(conflict.people.map((person) => person.name), ['Анна', 'Борис']);
      expect(conflict.people.first.spans, [
        (from: '2026-09-05', to: '2026-09-11', kind: AbsenceKey.annual),
      ]);
      expect(conflict.people.last.spans, [
        (from: '2026-09-07', to: '2026-09-07', kind: AbsenceKey.sick),
      ]);
      expect(report.employees.first.shortBlock, isTrue);
      expect(report.employees.last.noVacation, isTrue);
      final september = report.load.first.months[8];
      expect((september.share * 100).round(), 14);
      expect(september.over, isFalse);
      expect(report.load.last.name, 'Вся компания');
      expect(report.freeWeeks.first.from, '2026-09-14');
      expect(report.freeWeeks.every((week) => week.personDays == 0), isTrue);
      expect(report.freeWeeks, hasLength(5));
    });

    test('14 дней подряд и две рабочие недели — непрерывный отпуск', () {
      final solid = build(span(7, 20)).employees.single;
      expect(solid.shortBlock, isFalse);
      expect(solid.remaining, 11);
      final weekdays = build([...span(7, 11), ...span(14, 18)]);
      expect(weekdays.employees.single.vacationDays, 10);
      expect(weekdays.employees.single.shortBlock, isFalse);
    });

    test('согласуемая заявка на 14 дней тоже считается', () {
      final request = leave(from: '2026-09-07', to: '2026-09-20');
      expect(build(span(7, 11)).employees.single.shortBlock, isTrue);
      expect(
        build(span(7, 11), requests: [request]).employees.single.shortBlock,
        isFalse,
      );
      expect(
        build(const [], requests: [request]).employees.single.noVacation,
        isFalse,
      );
    });

    test('одиночное отсутствие в малой команде — не конфликт', () {
      expect(
        build([_day(1, '2026-03-02')], people: const [anna, boris]).conflicts,
        isEmpty,
      );
    });

    test('больше нормы, чужие года и виды не считаются', () {
      final report = build([
        for (var day = 1; day <= 31; day++)
          _day(1, '2026-07-${'$day'.padLeft(2, '0')}'),
        _day(1, '2025-07-01'),
        _day(1, '2026-08-03', 'business_trip'),
        _day(77, '2026-08-03'),
      ]);
      final row = report.employees.single;
      expect(row.vacationDays, 23);
      expect(row.overQuota, isTrue);
      expect(row.remaining, -2);
      expect(report.load.last.months[7].share, 0);
      expect(report.load.last.months[6], (share: 1.0, over: true));
    });

    test('прошлый год и пустой график', () {
      final report = build(const [], people: const [], today: '2027-01-01');
      expect(report.looksAhead, isFalse);
      expect(report.averageVacation, 0);
      expect(report.freeWeeks.first.from, '2026-01-05');
    });
  });
}
