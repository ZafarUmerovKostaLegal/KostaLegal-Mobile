import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/features/admin/domain/admin_logic.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/attendance/domain/entities/workday_settings.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';

import 'admin_test_support.dart';

const withMainAdmin = AdminUsersSummary(roles: {'Главный администратор': 1});

RateDraft draft({
  double amount = 130,
  String currency = 'USD',
  String? from,
  String? to,
  String? projectId,
}) => RateDraft(
  kind: RateKind.billable,
  amount: amount,
  currency: currency,
  from: from,
  to: to,
  projectId: projectId,
);

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  group('права', () {
    test('зависят от роли и разрешений', () {
      expect(mainAdminAccess.canManageUsers, isTrue);
      expect(partnerAccess.canManageUsers, isTrue);
      expect(partnerAccess.mainAdmin, isFalse);
      expect(managerAccess.canManageUsers, isFalse);
      expect(managerAccess.canManageProjects, isTrue);
      expect(managerAccess.canManageRates(RateKind.billable), isFalse);
      expect(guestAccess.canManageProjects, isFalse);
      const rates = AdminAccess(
        User(
          id: 9,
          email: '',
          displayName: '',
          role: 'Сотрудник',
          permissions: {'hourly_rates_can_manage': true},
        ),
      );
      expect(rates.canManageRates(RateKind.billable), isTrue);
      expect(rates.canManageRates(RateKind.cost), isFalse);
    });

    test('главного администратора назначает только он сам', () {
      expect(
        assignableRoles(partnerAccess, withMainAdmin).first,
        'Администратор',
      );
      expect(
        assignableRoles(mainAdminAccess, withMainAdmin),
        contains(mainAdminRole),
      );
      expect(
        assignableRoles(
          partnerAccess,
          const AdminUsersSummary(roles: {'Главный администратор': 0}),
        ),
        contains(mainAdminRole),
      );
    });

    test('чужого главного администратора менять нельзя', () {
      expect(
        userChangeProblem(partnerAccess, chief),
        contains('только он сам'),
      );
      expect(userChangeProblem(partnerAccess, lawyer), isNull);
      expect(userChangeProblem(managerAccess, lawyer), contains('прав'));
      expect(
        roleChangeProblem(mainAdminAccess, chief, 'Сотрудник'),
        contains('Нельзя снять роль с себя'),
      );
      expect(roleChangeProblem(mainAdminAccess, lawyer, 'Партнер'), isNull);
    });

    test('предупреждение зависит от того, кто передаёт роль', () {
      expect(
        roleChangeWarning(mainAdminAccess, lawyer, mainAdminRole),
        contains('ваша роль станет «Партнер»'),
      );
      expect(
        roleChangeWarning(partnerAccess, lawyer, mainAdminRole),
        contains('назначается один раз'),
      );
      expect(roleChangeWarning(mainAdminAccess, lawyer, 'Партнер'), isNull);
    });

    test('роль в учёте времени требует должность', () {
      expect(
        ttRoleChangeProblem(newcomer, TimeTrackingRole.user),
        contains('укажите должность'),
      );
      expect(ttRoleChangeProblem(newcomer, TimeTrackingRole.none), isNull);
      expect(ttRoleChangeProblem(lawyer, TimeTrackingRole.manager), isNull);
      expect(positionChangeProblem(lawyer, null), contains('нельзя убрать'));
      expect(positionChangeProblem(blockedUser, ' '), isNull);
      expect(positionChangeProblem(lawyer, 'Counsel'), isNull);
    });
  });

  test('список должностей собирается без повторов', () {
    final positions = positionCatalog(
      ['counsel', ' '],
      [lawyer, const AdminUser(id: 8, position: 'Архивариус')],
    );
    expect(positions.where((p) => p.toLowerCase() == 'counsel'), ['counsel']);
    expect(positions, contains('Архивариус'));
    expect(searchText(positions, 'АРХИВ'), ['Архивариус']);
  });

  test('инициалы', () {
    expect(userInitials(lawyer), 'MSK');
    expect(userInitials(newcomer), 'ОН');
    expect(userInitials(const AdminUser(id: 5)), 'I5');
    expect(normalizeInitials(' ёж-12 zumabcdef'), 'ЕЖZUMABC');
    expect(initialsProblem('AB'), isNotNull);
    expect(initialsProblem(''), isNull);
    expect(initialsProblem('ABC'), isNull);
  });

  test('числа, деньги и часы', () {
    expect(parseAmount('1 250,5'), 1250.5);
    expect(parseAmount('abc'), isNull);
    expect(parseCapacity('0'), isNull);
    expect(parseCapacity('169'), isNull);
    expect(parseCapacity('37,5'), 37.5);
    expect(formatNumber(100), '100');
    expect(formatNumber(12.5), '12.5');
    expect(formatMoney(1250000, 'UZS'), '1\u00A0250\u00A0000\u00A0UZS');
    expect(formatMoney(150.5, 'USD'), '150,50\u00A0USD');
    expect(formatHours(12.5), '12:30');
    expect(formatHours(0.999), '1:00');
  });

  group('ставки', () {
    test('период и текущая ставка', () {
      expect(ratePeriod(openRate), 'с 01.01.2026');
      expect(ratePeriod(projectRate), '01.01.2025 – 31.12.2025');
      expect(ratePeriod(costRate), 'Без ограничения по датам');
      expect(rateIsCurrent(openRate, '2026-12-17'), isTrue);
      expect(rateIsCurrent(projectRate, '2026-12-17'), isFalse);
      expect(dayBefore('2026-03-01'), '2026-02-28');
    });

    test('новая ставка завершает прежнюю в той же области', () {
      final closing = rateToClose([
        openRate,
        projectRate,
      ], draft(from: '2026-12-20'));
      expect(closing?.rate, openRate);
      expect(closing?.to, '2026-12-19');
      expect(rateToClose([openRate], draft()), isNull);
      expect(
        rateToClose([openRate], draft(from: '2026-12-20', currency: 'EUR')),
        isNull,
      );
      expect(rateToClose([openRate], draft(from: '2025-12-20')), isNull);
    });

    test('проверяет сумму, даты и пересечения', () {
      final rates = [openRate, projectRate];
      expect(rateProblem(rates, draft(amount: 0)), contains('больше нуля'));
      expect(
        rateProblem(rates, draft(from: '2026-02-02', to: '2026-02-01')),
        contains('позже'),
      );
      expect(
        rateProblem(rates, draft(from: '2026-12-20')),
        contains('пересекается'),
      );
      expect(
        rateProblem(rates, draft(from: '2026-12-20'), closingId: 'r1'),
        isNull,
      );
      expect(
        rateProblem(rates, draft(from: '2026-01-01'), editingId: 'r1'),
        isNull,
      );
      expect(rateProblem(rates, draft(to: '2025-12-31')), isNull);
      expect(
        rateProblem(rates, draft(from: '2025-06-01', projectId: 'a1')),
        contains('150,50'),
      );
    });

    test('новый период начинается только при сдвиге даты', () {
      expect(rateStartsNewPeriod(openRate, draft(from: '2026-05-01')), isTrue);
      expect(rateStartsNewPeriod(openRate, draft(from: '2026-01-01')), isFalse);
      expect(rateStartsNewPeriod(openRate, draft()), isFalse);
      expect(
        rateStartsNewPeriod(
          openRate,
          draft(from: '2026-05-01', currency: 'EUR'),
        ),
        isFalse,
      );
    });

    test('общие идут первыми, проектные по названию и дате', () {
      const late = UserRate(
        id: 'b',
        kind: RateKind.billable,
        amount: 1,
        currency: 'USD',
        from: '2026-06-01',
        projectId: 'a1',
      );
      expect(sortRates([late, projectRate, openRate], (id) => id), [
        openRate,
        projectRate,
        late,
      ]);
    });
  });

  group('проекты', () {
    test('активность', () {
      bool active({
        bool archived = false,
        bool paused = false,
        String status = '',
        String? end,
      }) => projectIsActive(
        archived: archived,
        paused: paused,
        status: status,
        end: end,
        now: DateTime.utc(2026, 12, 17, 12),
      );
      expect(active(), isTrue);
      expect(active(archived: true), isFalse);
      expect(active(paused: true), isFalse);
      expect(active(status: 'Paused'), isFalse);
      expect(active(end: '2026-12-17T00:00:00'), isTrue);
      expect(active(end: '2026-12-16'), isFalse);
    });

    test('сортировка, поиск и фильтр', () {
      final sorted = sortProjects(testProjects.reversed);
      expect(sorted.map((p) => p.id), ['a1', 'a2', 'b1', 'z1']);
      expect(searchProjects(sorted, 'альфа споры').single.id, 'a2');
      expect(projectsByStatus(sorted, ProjectStatus.archived).single.id, 'z1');
      expect(projectsByStatus(sorted, ProjectStatus.active), hasLength(3));
      expect(partnerProjectIds(testProjects, 3), ['a1', 'a2']);
    });

    test('неизвестный проект остаётся в списке', () {
      final assigned = assignedProjects(testProjects, ['a1', 'lost']);
      expect(assigned.map((p) => p.id), ['a1', 'lost']);
      expect(assigned.last.name, 'Неизвестный проект');
    });

    test('понятный текст про правило партнёра', () {
      expect(
        projectAccessError(
          'По проекту «Сделка» среди пользователей нет партнёра',
        ),
        'У проекта «Сделка» должен остаться хотя бы один сотрудник с '
        'должностью партнёра',
      );
      expect(projectAccessError('Нет сети'), 'Нет сети');
    });
  });

  test('периоды', () {
    final day = DateTime(2026, 12, 17);
    expect(periodRange(day, PeriodSpan.week), ('2026-12-14', '2026-12-20'));
    expect(periodRange(day, PeriodSpan.month), ('2026-12-01', '2026-12-31'));
    expect(periodRange(day, PeriodSpan.quarter), ('2026-10-01', '2026-12-31'));
    expect(periodRange(day, PeriodSpan.year), ('2026-01-01', '2026-12-31'));
    expect(periodRange(day, PeriodSpan.all).$2, '2026-12-17');
    expect(periodTitle(day, PeriodSpan.month), 'Декабрь 2026');
    expect(periodTitle(day, PeriodSpan.quarter), '4 квартал 2026');
    expect(periodTitle(day, PeriodSpan.year), '2026 год');
    expect(periodTitle(day, PeriodSpan.all), 'За всё время');
    expect(
      periodRange(
        shiftPeriod(DateTime(2026, 3, 31), PeriodSpan.month, -1),
        PeriodSpan.month,
      ),
      ('2026-02-01', '2026-02-28'),
    );
    expect(
      periodRange(shiftPeriod(day, PeriodSpan.quarter, 1), PeriodSpan.quarter),
      ('2027-01-01', '2027-03-31'),
    );
    expect(shiftPeriod(day, PeriodSpan.week, -1), DateTime(2026, 12, 10));
    expect(shiftPeriod(day, PeriodSpan.all, 5), day);
  });

  group('опоздания', () {
    test('считаются по первой отметке с учётом порога', () {
      final source = FakeAttendanceRepository();
      final report = buildLateReport(
        records: source.records.reversed.toList(),
        daily: source.daily,
        workday: const WorkdaySettings(lateMinutes: 10),
      );
      expect(report.total, 3);
      expect(report.onTime, 1);
      expect(report.late.map((e) => (e.name, e.minutesLate)), [
        ('Олег Новиков', 77),
        ('Вера Громова', 31),
      ]);
      expect(report.late.last.explanation, contains('пробке'));
      expect(report.late.first.explanation, isNull);
    });

    test('без номера сопоставляет по имени', () {
      final report = buildLateReport(
        records: [punch('', ' вера  громова', 9, 30), punch('', '', 9, 0)],
        daily: FakeAttendanceRepository().daily,
        workday: WorkdaySettings.defaults,
      );
      expect(report.total, 2);
      expect(report.late.single.explanation, isNotNull);
    });
  });
}
