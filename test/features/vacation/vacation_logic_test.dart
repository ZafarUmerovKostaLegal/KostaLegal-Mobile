import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/vacation/data/vacation_parsers.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_access.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_logic.dart';

import 'vacation_test_support.dart';

void main() {
  group('статусы и права', () {
    test('подписи статусов как в вебе', () {
      expect(leaveStatusLabel(leave()), 'У курирующего партнёра');
      expect(
        leaveStatusLabel(leave(partnerEmail: vacationManagingPartnerEmail)),
        'У управляющего партнёра',
      );
      expect(
        leaveStatusLabel(leave(status: LeaveStatus.pendingFinal)),
        'У управляющего партнёра',
      );
      expect(
        leaveStatusLabel(leave(status: LeaveStatus.approved)),
        'Утверждено',
      );
    });

    test('решает назначенный партнёр, финал — управляющий', () {
      expect(canDecideLeave(leave(), partner), isTrue);
      expect(canDecideLeave(leave(), employee), isFalse);
      const managing = VacationViewer(
        id: 30,
        email: vacationManagingPartnerEmail,
        name: 'MP',
      );
      expect(
        canDecideLeave(leave(status: LeaveStatus.pendingFinal), managing),
        isTrue,
      );
      expect(
        canDecideLeave(leave(status: LeaveStatus.pendingFinal), partner),
        isFalse,
      );
      expect(canDecideVacationRequests(partner), isTrue);
      expect(canDecideVacationRequests(employee), isFalse);
      expect(canDecideVacationRequests(managing), isTrue);
    });

    test('отозвать можно до решения, отменить — после утверждения', () {
      expect(canWithdrawLeave(leave(), employee), isTrue);
      expect(canWithdrawLeave(leave(), partner), isFalse);
      expect(
        canWithdrawLeave(leave(status: LeaveStatus.approved), employee),
        isFalse,
      );
      expect(
        canCancelApprovedLeave(leave(status: LeaveStatus.approved), employee),
        isTrue,
      );
    });
  });

  group('проверка заявки', () {
    String? check(String from, String to, {LeaveBalance? b, int? p = 20}) =>
        validateLeaveDraft(
          kind: 'annual_vacation',
          dateFrom: from,
          dateTo: to,
          partnerUserId: p,
          balance: b ?? balance,
        );

    test('даты и партнёр обязательны', () {
      expect(
        validateLeaveDraft(
          kind: 'annual_vacation',
          dateFrom: null,
          dateTo: null,
          partnerUserId: 20,
          balance: balance,
        ),
        'Укажите дату начала и окончания.',
      );
      expect(check('2027-03-01', '2027-03-14', p: null), contains('партнёра'));
    });

    test('14 дней подряд проходят, 10 — нет, 5 дробных — да', () {
      expect(check('2027-03-01', '2027-03-14'), isNull);
      expect(check('2027-03-01', '2027-03-10'), contains('Дробный'));
      expect(check('2027-03-01', '2027-03-05'), isNull);
    });

    test('не больше остатка', () {
      const low = LeaveBalance(
        year: 2027,
        entitledDays: 21,
        usedDays: 14,
        pendingDays: 0,
        remainingDays: 7,
        continuousSatisfied: true,
      );
      expect(check('2027-06-01', '2027-06-10', b: low), contains('доступно 7'));
      expect(check('2027-06-01', '2027-06-07', b: low), isNull);
    });

    test('неоплачиваемый отпуск не проверяет остаток', () {
      expect(
        validateLeaveDraft(
          kind: 'day_off',
          dateFrom: '2027-03-01',
          dateTo: '2027-03-30',
          partnerUserId: 20,
          balance: balance,
        ),
        isNull,
      );
    });
  });

  group('даты и календарь', () {
    test('календарные дни включительно и подписи', () {
      expect(leaveDaysInclusive('2027-02-27', '2027-03-02'), 4);
      expect(
        formatVacationRange('2027-03-03', '2027-03-16'),
        '3–16 марта 2027',
      );
      expect(
        formatVacationRange('2027-02-28', '2027-03-03', currentYear: 2027),
        '28 фев – 3 мар',
      );
      expect(daysWord(21), '21 день');
      expect(daysWord(14), '14 дней');
    });

    AbsenceDay day(int id, String date, [String kind = 'annual_vacation']) =>
        AbsenceDay(
          employeeId: id,
          name: 'P$id',
          date: date,
          kind: kind,
          kindCode: 1,
        );

    test('отрезки по месяцу и вокруг дня', () {
      final days = [
        day(1, '2027-02-27'),
        day(1, '2027-02-28'),
        day(1, '2027-03-01'),
        day(1, '2027-03-02'),
        day(2, '2027-03-10'),
        day(2, '2027-03-11', 'remote_work'),
      ];
      final runs = absenceRunsInMonth(days, 2027, 3);
      expect(runs.map((r) => '${r.name} ${r.from}..${r.to}'), [
        'P1 2027-02-27..2027-03-02',
        'P2 2027-03-10..2027-03-10',
        'P2 2027-03-11..2027-03-11',
      ]);
      final run = absenceRunAround(absencesByDate(days), days[2]);
      expect((run.from, run.to), ('2027-02-27', '2027-03-02'));
      expect(peopleByMonth(days, 2027)[2], 2);
    });

    test('ближайшее отсутствие и обратный отсчёт', () {
      final r = nearestLeave([
        leave(
          id: 1,
          status: LeaveStatus.declined,
          from: '2027-01-05',
          to: '2027-01-06',
        ),
        leave(
          id: 2,
          status: LeaveStatus.approved,
          from: '2027-01-10',
          to: '2027-01-12',
        ),
      ], '2027-01-08');
      expect(r?.id, 2);
      expect(leaveCountdown(r!, '2027-01-08'), 'через 2 дн.');
      expect(leaveCountdown(r, '2027-01-09'), 'завтра');
      expect(leaveCountdown(r, '2027-01-11'), 'идёт сейчас');
    });
  });

  group('парсеры', () {
    test('заявки из {items} и баланс с умолчаниями', () {
      final list = parseLeaveRequests({
        'items': [
          {
            'id': 5,
            'status': 'pending_final',
            'kind': 'sick_leave',
            'kind_code': 2,
            'employee_user_id': 10,
            'employee_full_name': 'Ivan',
            'date_from': '2027-04-01',
            'date_to': '2027-04-03',
            'created_at': '2027-03-01T10:00:00Z',
          },
          {'id': 'bad'},
        ],
      });
      expect(list, hasLength(1));
      expect(list.first.status, LeaveStatus.pendingFinal);
      expect(list.first.daysCount, 3);

      final b = parseLeaveBalance({
        'year': 2027,
        'entitled_days': 21,
        'used_days': 2,
        'remaining_days': 19,
        'flexible_days_used': 2,
      });
      expect(b.minContinuousDays, 14);
      expect(b.flexibleDaysRemaining, 5);
    });

    test('неоплачиваемый отпуск всегда так называется', () {
      final kinds = parseLeaveKinds([
        {'kind': 'day_off', 'kind_code': 3, 'label_ru': 'Отгул'},
        {'kind': 'remote_work', 'kind_code': 5, 'label_ru': 'Удалёнка'},
      ]);
      expect(kinds.map((k) => k.label), ['Неоплачиваемый отпуск', 'Удалёнка']);
    });
  });
}
