import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_projects_gateway.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_projects_parser.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_projects.dart';

import 'tt_projects_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json'},
);

void main() {
  final requests = <http.Request>[];
  late http.Response Function(http.Request request) answer;
  late TtProjectsGateway gateway;

  setUp(() {
    requests.clear();
    gateway = TtProjectsGateway(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://gw.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          return answer(request);
        }),
      ),
    );
  });

  String route([int index = 0]) =>
      '${requests[index].method} '
      '${requests[index].url.toString().replaceFirst('https://gw.test/api/v1/time-tracking', '')}';
  Map<String, dynamic> body([int index = 0]) =>
      jsonDecode(requests[index].body) as Map<String, dynamic>;

  test('reads clients in both key styles', () async {
    answer = (_) => _json({
      'items': [
        {
          'id': 'a',
          'name': 'Альфа',
          'currency': 'uzs',
          'invoice_due_days_after_issue': '10',
          'tax_percent': '12.50',
          'contact_name': 'Ольга',
          'is_archived': true,
          'integration': 'macroview',
          'created_at': '2024-01-01',
          'extra_contacts': [
            {'id': 'c', 'name': 'Иван', 'phone': null},
            {'name': 'без id'},
          ],
        },
        {'id': 'b', 'name': 'Бета', 'taxPercent': 3, 'isArchived': false},
        {'name': 'без id'},
      ],
    });
    final [first, second] = await gateway.clients();
    expect(route(), 'GET /clients?includeArchived=true');
    expect(first.archived, isTrue);
    expect(first.contacts.single.name, 'Иван');
    expect(
      (first.details.currency, first.details.dueDays, first.details.tax),
      ('UZS', 10, 12.5),
    );
    expect(first.details.integration, 'macroview');
    expect((second.details.currency, second.details.tax), ('USD', 3));
    expect(second.details.dueDays, isNull);
  });

  test('sends client and contact changes', () async {
    answer = (_) => _json({'id': 'a', 'name': 'Альфа'});
    await gateway.createClient(
      const ClientDraft(name: ' Альфа ', tax: 12, email: ' '),
    );
    expect(route(), 'POST /clients');
    expect(body(), {
      'name': 'Альфа',
      'address': null,
      'currency': 'USD',
      'invoiceDueMode': 'custom',
      'invoiceDueDaysAfterIssue': 15,
      'taxPercent': 12,
      'tax2Percent': null,
      'discountPercent': null,
      'phone': null,
      'email': null,
      'contactName': null,
      'contactPhone': null,
      'contactEmail': null,
      'integration': null,
    });
    await gateway.updateClient('a/1', const ClientDraft(name: 'Б'));
    await gateway.setClientArchived('a', true);
    await gateway.saveContact('a', const ClientContact(name: ' Иван '));
    await gateway.saveContact('a', const ClientContact(id: 'c', name: 'Иван'));
    await gateway.deleteContact('a', 'c');
    await gateway.deleteClient('a');
    expect(route(1), 'PATCH /clients/a%2F1');
    expect(body(2), {'isArchived': true, 'is_archived': true});
    expect(route(3), 'POST /clients/a/contacts');
    expect(body(3), {'name': 'Иван', 'phone': null, 'email': null});
    expect(route(4), 'PATCH /clients/a/contacts/c');
    expect(route(5), 'DELETE /clients/a/contacts/c');
    expect(route(6), 'DELETE /clients/a');
  });

  test('reads projects', () async {
    answer = (_) => _json([
      {
        'id': 'p',
        'client_id': 'a',
        'name': 'Проект',
        'currency': 'eur',
        'end_date': '2026-05-01T00:00:00',
        'records_language': 'ru',
        'project_type': 'hour_package',
        'billable_rate_type': 'project_billable_rate',
        'project_billable_rate_amount': '150.00',
        'package_hours_per_month': '10',
        'budget_resets_every_month': true,
        'partnerAuthUserIds': [3, '4', 0],
        'participant_auth_user_ids': [5],
        'status': 'paused',
        'deletable': true,
      },
      {'id': 'x', 'name': 'без клиента'},
    ]);
    final project = (await gateway.projects()).single;
    expect(
      route(),
      'GET /projects?includeArchived=true&includeBudgetMetrics=false',
    );
    expect(project.type, ProjectType.hourPackage);
    expect((project.currency, project.end), ('EUR', '2026-05-01'));
    expect((project.projectRateMode, project.projectRate), (true, 150));
    expect(project.partnerIds, {3, 4});
    expect(project.memberIds, {5});
    expect(
      (
        project.russianRecords,
        project.pausedFlag,
        project.monthlyReset,
        project.deletable,
      ),
      (true, true, true, true),
    );
  });

  test('budgets are requested by forty projects', () async {
    answer = (request) => _json({
      request.url.queryParameters['ids']!.split(',').first: {
        'budgetDisplayValue': '100',
        'budget_spent_value': 50,
        'budgetProgressPercent': '50.0',
        'hasBudgetConfigured': true,
        'loggedHoursValue': '1.5',
      },
      'broken': null,
    });
    final parts = await gateway.budgets([
      for (var i = 0; i < 45; i++) 'p$i',
    ]).toList();
    expect(requests, hasLength(2));
    expect(requests[1].url.queryParameters['ids'], 'p40,p41,p42,p43,p44');
    expect(
      parts.first['p0'],
      const ProjectBudgetUse(
        limit: 100,
        spent: 50,
        percent: 50,
        hours: 1.5,
        configured: true,
      ),
    );
    expect(parts.last.keys, ['p40']);
  });

  group('project body', () {
    const base = ProjectForm(name: ' Проект ', code: ' ');

    test('hourly project with a soft budget', () {
      final json = projectBody(
        base.copyWith(progressAmount: () => 10, budgetAmount: () => 5),
      );
      expect(json['name'], 'Проект');
      expect(json['code'], isNull);
      expect(json['budgetType'], 'hourly_rate');
      expect(json['billableRateType'], 'person_billable_rate');
      expect(json['budgetAmount'], isNull);
      expect(json['progressBudgetAmount'], '10');
      expect(json['budgetAlertThresholdPercent'], isNull);
      expect(json.containsKey('packageFeeAmount'), isFalse);
    });

    test('money, hours and shared rate', () {
      final json = projectBody(
        base.copyWith(
          budget: ProjectBudgetKind.both,
          budgetAmount: () => 1000.5,
          budgetHours: () => 20,
          projectRateMode: true,
          projectRate: () => 99,
          alerts: true,
          alertPercent: () => null,
        ),
      );
      expect(json.containsKey('budgetType'), isFalse);
      expect((json['budgetAmount'], json['budgetHours']), ('1000.5', '20'));
      expect(json['projectBillableRateAmount'], '99');
      expect(json['budgetAlertThresholdPercent'], '70');
    });

    test('package, fixed fee, non billable and no budget', () {
      final package = projectBody(
        base.copyWith(
          type: ProjectType.hourPackage,
          packageHours: () => 10,
          packageFee: () => 900,
          budgetAmount: () => 1,
        ),
      );
      expect(
        (
          package['packageHoursPerMonth'],
          package['budgetHours'],
          package['packageFeeAmount'],
          package['budgetAmount'],
        ),
        ('10', '10', '900', '900'),
      );
      final fixed = projectBody(
        base.copyWith(
          type: ProjectType.fixedFee,
          budget: ProjectBudgetKind.money,
          budgetAmount: () => 5,
          progressAmount: () => 7,
        ),
      );
      expect(
        (fixed['budgetAmount'], fixed['progressBudgetAmount']),
        ('5', null),
      );
      expect(
        projectBody(
          base.copyWith(type: ProjectType.nonBillable, projectRateMode: true),
        )['billableRateType'],
        isNull,
      );
      final none = projectBody(
        base.copyWith(
          type: ProjectType.noBudget,
          monthlyReset: true,
          alerts: true,
          budgetHours: () => 5,
        ),
      );
      expect(none['budgetType'], 'no_budget');
      expect(
        (none['budgetResetsEveryMonth'], none['sendBudgetAlerts']),
        (false, false),
      );
      expect(none['budgetHours'], isNull);
    });
  });

  test('creates a project with rates or with ids only', () async {
    answer = (_) => _json({'id': 'n', 'client_id': 'a', 'name': 'Н'});
    const members = [NewProjectMember(2, 120.5), NewProjectMember(3, 200)];
    await gateway.createProject(
      'a',
      const ProjectForm(name: 'Н'),
      members: members,
      tasks: const ['Emails'],
    );
    expect(route(), 'POST /clients/a/projects');
    expect(body()['initialTaskNames'], ['Emails']);
    expect(body()['reportVisibility'], 'managers_only');
    expect(body()['initialProjectAccessMembers'], [
      {'authUserId': 2, 'billableHourlyAmount': 120.5},
      {'authUserId': 3, 'billableHourlyAmount': 200},
    ]);
    await gateway.createProject(
      'a',
      const ProjectForm(name: 'Н', projectRateMode: true, projectRate: 5),
      members: members,
      tasks: const [],
    );
    expect(body(1)['initialTimeTrackingUserAuthIds'], [2, 3]);
    expect(body(1).containsKey('initialProjectAccessMembers'), isFalse);
    expect(body(1)['initialTaskNames'], isEmpty);
  });

  test('changes a project', () async {
    answer = (_) => _json({'id': 'deal', 'client_id': 'alpha', 'name': 'Н'});
    await gateway.updateProject(deal, const ProjectForm(name: 'Н'));
    expect(route(), 'PATCH /clients/alpha/projects/deal');
    expect(body().containsKey('currency'), isFalse);
    expect(body().containsKey('reportVisibility'), isFalse);
    await gateway.updateProject(
      deal,
      const ProjectForm(name: 'Н', currency: 'EUR'),
    );
    expect(body(1)['currency'], 'EUR');
    await gateway.setProjectArchived(deal, true);
    await gateway.setProjectArchived(deal, false);
    await gateway.setProjectPaused(deal, true);
    expect(body(2), {
      'isArchived': true,
      'is_archived': true,
      'isPaused': false,
      'is_paused': false,
    });
    expect(body(3), {
      'isArchived': false,
      'is_archived': false,
      'endDate': null,
    });
    expect(body(4), {'isPaused': true, 'is_paused': true});
    await gateway.duplicateProject(deal, const [2]);
    expect(body(5)['name'], 'Сделка с активами (копия)');
    expect((body(5)['code'], body(5)['endDate']), (null, null));
    expect(body(5).containsKey('initialTimeTrackingUserAuthIds'), isFalse);
    await gateway.duplicateProject(audit, const [2]);
    expect(body(6)['initialTimeTrackingUserAuthIds'], [2]);
    expect(body(6)['packageFeeAmount'], '1500000');
    await gateway.deleteProject(deal);
    expect(route(7), 'DELETE /clients/alpha/projects/deal');
  });

  test('team access keeps the other projects of a person', () async {
    answer = (request) => _json({
      'projectIds': ['x', 'p'],
    });
    await gateway.addMember('p', 7, rate: 12.5);
    expect(route(1), 'PUT /users/7/project-access');
    expect(body(1), {
      'projectIds': ['x', 'p'],
      'projectBillableHourlyAmountsByProjectId': {'p': '12.5'},
    });
    await gateway.addMember('new', 7);
    expect(body(3), {
      'projectIds': ['x', 'p', 'new'],
    });
    await gateway.removeMember('p', 7);
    expect(body(5), {
      'projectIds': ['x'],
    });
    await gateway.removeMember('unknown', 7);
    expect(requests, hasLength(7));
  });

  test('an unreadable access list is never overwritten', () async {
    answer = (_) => _json({'unexpected': true});
    await expectLater(
      gateway.addMember('p', 7),
      throwsA(isA<ServerException>()),
    );
    expect(requests.map((request) => request.method), ['GET']);
  });

  test('reads members', () async {
    answer = (_) => _json({
      'items': [
        {'authUserId': 2, 'displayName': 'Мария', 'position': 'Associate'},
        {'auth_user_id': 3, 'email': 'p@example.test', 'isBlocked': true},
        {'displayName': 'без id'},
      ],
    });
    expect(await gateway.members('p'), const [
      ProjectMember(id: 2, name: 'Мария', position: 'Associate'),
      ProjectMember(id: 3, name: 'p@example.test', active: false),
    ]);
    expect(route(), 'GET /projects/p/time-tracking-assignees');
  });

  test('registration task billing', () async {
    answer = (_) => _json([
      {'id': 't0', 'name': 'Emails'},
      {'id': 't1', 'name': 'my mehnat registration', 'billing_mode': 'hourly'},
    ]);
    expect(await gateway.flatRegistration(deal), isFalse);
    await gateway.setFlatRegistration(deal, true);
    expect(route(2), 'PATCH /clients/alpha/projects/deal/tasks/t1');
    expect(body(2), {
      'billingMode': 'flat_fee',
      'flatFeeAmount': 230000,
      'flatFeeCurrency': 'UZS',
    });
    await gateway.setFlatRegistration(deal, false);
    expect(body(4), {
      'billingMode': 'hourly',
      'flatFeeAmount': null,
      'flatFeeCurrency': null,
    });
    answer = (_) => _json(const []);
    expect(await gateway.flatRegistration(deal), isNull);
  });

  test('reads the dashboard', () async {
    answer = (_) => _json({
      'currency': 'USD',
      'totals': {
        'total_hours': 12.5,
        'billable_hours': '10',
        'internal_costs_complete': false,
        'expense_equivalent_total': 50,
        'expense_count': 2,
      },
      'budget': {
        'has_budget': true,
        'budget_by': 'hours_and_money',
        'currency': 'USD',
        'money': {'budget': 100, 'spent': 120, 'remaining': 0},
        'hours': {'budget': 10, 'spent': 4},
      },
      'hours_by_week': [
        {'week_start': '2026-12-07', 'hours': 5, 'non_billable_hours': 1},
        {'week_start': '2026-11-30', 'hours': 2, 'billable_hours': 2},
        {'week_start': '', 'hours': 2},
      ],
      'tasks': [
        {'task_id': 't', 'name': 'Мелочь', 'hours': 1},
        {
          'task_id': 't2',
          'name': 'Главное',
          'hours': 3,
          'billable': false,
          'members': [
            {'user_id': 1, 'name': 'Мария', 'hours': 3},
          ],
        },
      ],
      'team': [
        {'name': 'Мария', 'hours': 3, 'billable_amount': 100},
      ],
      'invoices': [
        {'id': 'i', 'amount': 10, 'issued_at': '2026-12-01T10:00:00Z'},
      ],
    });
    final data = await gateway.dashboard(
      deal,
      from: '2026-12-01',
      to: '2026-12-31',
    );
    expect(
      route(),
      'GET /clients/alpha/projects/deal/dashboard'
      '?dateFrom=2026-12-01&dateTo=2026-12-31',
    );
    expect(
      (data!.hours, data.billableHours, data.costComplete),
      (12.5, 10, false),
    );
    expect(data.budget, const [
      BudgetSlice(limit: 100, spent: 120, currency: 'USD'),
      BudgetSlice(limit: 10, spent: 4),
    ]);
    expect(data.budget.first.remaining, -20);
    expect(data.weeks.map((week) => week.billable), [2, 4]);
    expect(data.tasks.first.name, 'Главное');
    expect(data.tasks.first.workers.single.hours, 3);
    expect(data.invoices.single.issued, '2026-12-01');
  });

  test('single and missing budgets', () {
    List<BudgetSlice> budget(Map<String, Object?> json) =>
        parseDashboard({'currency': 'EUR', 'budget': json}).budget;
    expect(
      budget({'has_budget': true, 'budget_by': 'hours', 'budget': 5}),
      const [BudgetSlice(limit: 5, spent: 0)],
    );
    expect(
      budget({'hasBudget': true, 'budgetBy': 'money', 'budget': 5}),
      const [BudgetSlice(limit: 5, spent: 0, currency: 'EUR')],
    );
    expect(budget({'has_budget': false, 'budget_by': 'money'}), isEmpty);
    expect(parseDashboard(null).tasks, isEmpty);
  });

  test('a missing dashboard is not an error', () async {
    answer = (_) => _json({'detail': 'Project not found'}, 404);
    expect(await gateway.dashboard(deal, from: 'a', to: 'b'), isNull);
    answer = (_) => _json({'detail': 'Сломалось'}, 500);
    await expectLater(
      gateway.dashboard(deal, from: 'a', to: 'b'),
      throwsA(isA<ServerException>()),
    );
  });

  test('server refusals are explained in Russian', () async {
    for (final (detail, text) in [
      (
        'Another project with this code already exists for this client',
        'таким кодом',
      ),
      ('Project has time entries; delete is not allowed', 'в архив'),
      ('end_date must be on or after start_date', 'раньше'),
      ('Среди пользователей нужен партнёр', 'хотя бы один'),
      ('Другое', 'Другое'),
    ]) {
      answer = (_) => _json({'detail': detail}, 409);
      await expectLater(
        gateway.deleteProject(deal),
        throwsA(
          isA<ServerException>().having(
            (error) => error.message,
            'message',
            contains(text),
          ),
        ),
        reason: detail,
      );
    }
  });
}
