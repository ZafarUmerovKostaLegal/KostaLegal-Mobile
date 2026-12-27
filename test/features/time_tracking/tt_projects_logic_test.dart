import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_projects.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_projects_logic.dart';

import 'tt_projects_test_support.dart';

UserRate _rate(
  String id,
  double amount, {
  String currency = 'USD',
  String? project,
  String? from,
  String? to,
}) => UserRate(
  id: id,
  kind: RateKind.billable,
  amount: amount,
  currency: currency,
  projectId: project,
  from: from,
  to: to,
);

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  test('numbers from client fields', () {
    expect(parsePercent('', 'Налог'), (null, null));
    expect(parsePercent('12,5', 'Налог'), (12.5, null));
    expect(parsePercent('101', 'Налог').$2, contains('от 0 до 100'));
    expect(parsePercent('abc', 'Налог').$2, startsWith('Налог'));
    expect(parseDueDays('0'), (0, null));
    expect(parseDueDays(''), (null, null));
    for (final wrong in ['-1', '1.5', '3651', 'x', '99999999999999999999']) {
      expect(parseDueDays(wrong).$1, isNull, reason: wrong);
      expect(parseDueDays(wrong).$2, isNotNull, reason: wrong);
    }
    expect(numberProblem('1 000,5', 'Лимит'), isNull);
    expect(numberProblem('', 'Лимит'), isNull);
    expect(numberProblem('много', 'Лимит'), 'Лимит: введите число');
    expect(amountText(null), '');
    expect(amountText(1500000), '1500000');
    expect(amountText(12.345), '12.345');
  });

  test('clients are searched by any contact and split by archive', () {
    final clients = [beta, alpha, oldClient];
    List<String> ids(String query, {bool archived = false}) => [
      for (final client in filterClients(
        clients,
        archived: archived,
        query: query,
      ))
        client.id,
    ];
    expect(ids(''), ['alpha', 'beta']);
    expect(ids('навои ким'), ['alpha']);
    expect(ids('111-22'), ['alpha']);
    expect(ids('старый'), isEmpty);
    expect(ids('старый', archived: true), ['old']);
    expect(clientTerms(alpha.details), contains('оплата за 15 дн.'));
    expect(clientTerms(alpha.details), contains('налог 12%'));
    expect(clientTerms(beta.details), 'UZS · оплата в день счёта');
    expect(clientTerms(oldClient.details), 'USD');
  });

  test('project state follows flags and the end date', () {
    expect(projectState(deal, projectsNow), ProjectState.active);
    expect(projectState(court, projectsNow), ProjectState.paused);
    expect(projectState(closed, projectsNow), ProjectState.archived);
    expect(
      projectState(
        const ProjectInfo(
          id: '1',
          clientId: 'c',
          name: 'n',
          archivedFlag: true,
          pausedFlag: true,
        ),
        projectsNow,
      ),
      ProjectState.archived,
    );
    expect(projectTypeLabel(audit), startsWith('Пакет: 10 ч в месяц за 1'));
    expect(projectTypeLabel(deal), 'Предельное вознаграждение');
    expect(projectDates(deal), 'с 01.10.2026');
    expect(projectDates(closed), 'до 16.12.2026');
    expect(projectDates(court), '');
  });

  test('projects are grouped by client and filtered', () {
    final projects = [deal, court, audit, closed];
    final names = {alpha.id: alpha.name};
    List<String> found(ProjectFilter filter) => [
      for (final group in groupProjects(
        projects,
        names,
        filter,
        partners: const {3},
        now: projectsNow,
      ))
        for (final project in group.projects) '${group.client}:${project.id}',
    ];
    expect(found(const ProjectFilter()), [
      'Альфа Групп:deal',
      'Клиент не найден:audit',
    ]);
    expect(found(const ProjectFilter(state: null)), hasLength(4));
    expect(found(const ProjectFilter(query: 'альфа sdsa')), [
      'Альфа Групп:deal',
    ]);
    expect(found(const ProjectFilter(state: null, partnerId: 3)), [
      'Альфа Групп:deal',
    ]);
    expect(
      found(const ProjectFilter(state: null, partnerId: noPartner)),
      hasLength(3),
    );
    expect(found(const ProjectFilter(state: null, clientId: 'beta')), [
      'Клиент не найден:audit',
      'Клиент не найден:closed',
    ]);
    expect(const ProjectFilter(clientId: 'a', partnerId: 0).count, 2);
  });

  test('the form restores the budget kind', () {
    ProjectBudgetKind kind(ProjectInfo project) =>
        formOfProject(project).budget;
    ProjectInfo info({
      ProjectType type = ProjectType.hourly,
      String budgetType = '',
      double? amount,
      double? progress,
      double? hours,
      double? fixed,
    }) => ProjectInfo(
      id: '1',
      clientId: 'c',
      name: 'n',
      type: type,
      budgetType: budgetType,
      budgetAmount: amount,
      progressAmount: progress,
      budgetHours: hours,
      fixedFee: fixed,
    );
    expect(kind(info()), ProjectBudgetKind.none);
    expect(kind(info(amount: 5)), ProjectBudgetKind.money);
    expect(kind(info(hours: 5)), ProjectBudgetKind.hours);
    expect(kind(info(hours: 5, progress: 1)), ProjectBudgetKind.both);
    expect(kind(info(progress: 5)), ProjectBudgetKind.none);
    expect(kind(info(budgetType: 'hourly_rate')), ProjectBudgetKind.hourlyRate);
    expect(kind(info(budgetType: 'money')), ProjectBudgetKind.money);
    expect(
      kind(info(budgetType: 'hours-and-money', hours: 2)),
      ProjectBudgetKind.hours,
    );
    final fixed = formOfProject(info(type: ProjectType.fixedFee, fixed: 900));
    expect((fixed.budget, fixed.budgetAmount), (ProjectBudgetKind.money, 900));
    expect(formOfProject(audit).packageHours, 10);
    expect(formOfProject(court).budgetHours, 40);
    expect(formOfProject(court).alertPercent, 70);
  });

  test('form rules', () {
    const ok = ProjectForm(name: 'Проект');
    expect(projectFormProblem(ok), isNull);
    expect(projectFormProblem(const ProjectForm()), contains('название'));
    expect(
      projectFormProblem(
        ok.copyWith(start: () => '2026-02-01', end: () => '2026-01-01'),
      ),
      contains('раньше'),
    );
    final fixed = withProjectType(ok, ProjectType.fixedFee);
    expect(fixed.budget, ProjectBudgetKind.money);
    expect(projectFormProblem(fixed), contains('гонорара'));
    expect(projectFormProblem(fixed.copyWith(budgetAmount: () => 10)), isNull);
    final package = ok.copyWith(type: ProjectType.hourPackage);
    expect(projectFormProblem(package), contains('пакета'));
    expect(
      projectFormProblem(
        package.copyWith(packageHours: () => 1, packageFee: () => 1),
      ),
      isNull,
    );
    final money = ok.copyWith(budget: ProjectBudgetKind.money);
    expect(projectFormProblem(money), contains('лимит'));
    expect(projectFormProblem(money.copyWith(progressAmount: () => 1)), isNull);
    final both = ok.copyWith(budget: ProjectBudgetKind.both);
    expect(projectFormProblem(both), 'Укажите лимит часов');
    expect(
      projectFormProblem(both.copyWith(budgetHours: () => 1)),
      'Укажите сумму бюджета',
    );
    final shared = ok.copyWith(projectRateMode: true);
    expect(projectFormProblem(shared), 'Укажите ставку проекта');
    expect(
      projectFormProblem(shared.copyWith(type: ProjectType.nonBillable)),
      isNull,
    );
    expect(
      projectFormProblem(ok.copyWith(alerts: true, alertPercent: () => 120)),
      contains('Порог'),
    );
  });

  test('member rate prefers the project, the currency and the date', () {
    const today = '2026-12-17';
    MemberRate? pick(List<UserRate> rates) =>
        memberRate(rates, 'p', 'USD', today);
    expect(pick(const []), isNull);
    final common = _rate('g', 100);
    final other = _rate('o', 90, project: 'x');
    expect(pick([other])?.source, RateSource.other);
    expect(pick([other, common])?.rate.id, 'g');
    final past = _rate('old', 1, project: 'p', to: '2026-01-01');
    final now = _rate('now', 2, project: 'p', from: '2026-01-02');
    expect(pick([common, past, now])?.rate.id, 'now');
    expect(pick([common, past])?.rate.id, 'old');
    final sums = _rate('uzs', 5, currency: 'UZS', from: '2026-05-01');
    expect(pick([sums, common])?.rate.id, 'g');
    expect(hasCurrentRate([past], 'USD', today), isFalse);
    expect(hasCurrentRate([sums], 'uzs', today), isTrue);
  });

  test('people for the team', () {
    const people = [
      Colleague(id: 1, name: 'Яна', position: 'Associate'),
      Colleague(id: 2, name: 'Анна', position: 'Партнёр'),
      Colleague(id: 3, name: 'Служба', email: 'info@example.test'),
      Colleague(id: 4, name: 'Главный  администратор'),
    ];
    final free = projectCandidates(people, {1});
    expect(free.map((person) => person.id), [2]);
    expect(searchCandidates(people, 'анна парт').map((person) => person.id), [
      2,
    ]);
    expect(isPartnerPosition('Senior Partner'), isTrue);
    expect(isPartnerPosition('IT specialist'), isFalse);
  });

  test('project codes match the web version', () {
    expect(projectCodeToken('Сделка'), 'SDLK');
    expect(projectCodeToken('Сделка с активами'), 'SDSS');
    expect(projectCodeToken('Аа'), 'AAXX');
    expect(projectCodeToken(' - '), 'XXXX');
    expect(projectCodeToken('Tax 2026'), 'TX20');
    String suggest(String name, List<ProjectInfo> projects) =>
        suggestProjectCode(
          name: name,
          client: alpha,
          clients: [beta, alpha, oldClient],
          projects: projects,
        );
    expect(suggest('', const []), 'KL-ALFA-02/01');
    expect(suggest('Сделка', const []), 'KL-SDLK-02/01');
    expect(
      suggest('Сделка', const [
        ProjectInfo(
          id: '1',
          clientId: 'alpha',
          name: '',
          code: 'kl-sdlk-02/07',
        ),
        ProjectInfo(id: '2', clientId: 'beta', name: '', code: 'KL-SDLK-02/50'),
      ]),
      'KL-SDLK-02/08',
    );
  });

  test('hours chart trims empty edges and groups long periods', () {
    List<ProjectWeek> weeks(int count) => [
      for (var i = 0; i < count; i++)
        ProjectWeek(
          start: DateTime(2024, 1, 1 + 7 * i),
          billable: i == 0 || i == count - 1 ? 0 : 2,
          nonBillable: i == 0 || i == count - 1 ? 0 : 1,
        ),
    ];
    expect(projectHoursBars(const []), isEmpty);
    expect(projectHoursBars(weeks(2)), isEmpty);
    final short = projectHoursBars(weeks(5));
    expect(short, hasLength(3));
    expect(short.first.label, startsWith('8 янв'));
    expect(short.first.hours, 3);
    final months = projectHoursBars(weeks(40));
    expect(months.length, lessThan(12));
    expect(
      months.fold<double>(0, (sum, bar) => sum + bar.hours),
      closeTo(38 * 3, 0.001),
    );
    final years = projectHoursBars(weeks(150));
    expect(years.map((bar) => bar.label), ['2024', '2025', '2026']);
  });
}
