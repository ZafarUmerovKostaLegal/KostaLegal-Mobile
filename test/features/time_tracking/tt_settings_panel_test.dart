import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/app_controls.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_catalog.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_settings_repository.dart';
import 'package:kosta_legal/features/time_tracking/presentation/settings/time_tracking_settings_panel.dart';
import 'package:kosta_legal/features/time_tracking/time_tracking_composition.dart';

import '../accounting/accounting_test_support.dart';
import 'tt_firm_banks_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

class _Settings extends Fake implements TtSettingsRepository {
  bool offline = false;
  final tasks = <CreateTtTaskInput>[];
  final categories = <CreateTtExpenseCategoryInput>[];
  final teams = <CreateTtTeamInput>[];

  @override
  Future<List<TtClient>> listClients({bool includeArchived = false}) async {
    if (offline) throw const NetworkException();
    return const [
      TtClient(id: 'c1', name: 'Акме Групп'),
      TtClient(id: 'c2', name: 'Бета Банк'),
    ];
  }

  @override
  Future<List<TtProject>> listProjects(String clientId) async => [
    if (clientId == 'c1')
      const TtProject(id: 'p1', name: 'Сделка Альфа', code: 'A-1'),
  ];

  @override
  Future<List<TtTask>> listTasks(String clientId, String projectId) async => [
    TtTask(
      id: 't1',
      projectId: projectId,
      name: 'Переговоры',
      billableByDefault: true,
      billingMode: 'hourly',
      defaultBillableRate: 200,
    ),
  ];

  @override
  Future<TtTask> createTask(
    String clientId,
    String projectId,
    CreateTtTaskInput input,
  ) async {
    tasks.add(input);
    return (await listTasks(clientId, projectId)).first;
  }

  @override
  Future<List<TtExpenseCategory>> listExpenseCategories(
    String clientId, {
    bool includeArchived = false,
  }) async => [
    for (final (id, name) in [
      ('e1', 'Такси'),
      if (includeArchived) ('e2', 'Факс'),
    ])
      TtExpenseCategory(
        id: id,
        clientId: clientId,
        name: name,
        hasUnitPrice: false,
        isArchived: id == 'e2',
        deletable: true,
      ),
  ];

  @override
  Future<TtExpenseCategory> createExpenseCategory(
    String clientId,
    CreateTtExpenseCategoryInput input,
  ) async {
    categories.add(input);
    return (await listExpenseCategories(clientId)).first;
  }

  @override
  Future<List<TtTeam>> listTeams({bool includeArchived = false}) async =>
      const [
        TtTeam(
          id: 'g1',
          name: 'Судебная практика',
          partnerAuthUserId: 1,
          memberAuthUserIds: [2],
          isArchived: false,
        ),
        TtTeam(
          id: 'g2',
          name: 'Налоги',
          partnerAuthUserId: 1,
          memberAuthUserIds: [],
          isArchived: false,
        ),
      ];

  @override
  Future<TtTeam> createTeam(CreateTtTeamInput input) async {
    teams.add(input);
    return (await listTeams()).first;
  }

  @override
  Future<List<TtOrgUser>> listOrgUsers() async => const [
    TtOrgUser(
      authUserId: 1,
      email: 'partner@test.uz',
      displayName: 'Анна Партнёр',
      role: 'Партнер',
    ),
    TtOrgUser(
      authUserId: 2,
      email: 'lawyer@test.uz',
      displayName: 'Борис Юрист',
      role: 'Юрист',
    ),
  ];
}

void main() {
  late _Settings settings;

  setUp(() => settings = _Settings());

  Future<void> pump(
    WidgetTester tester, {
    bool canManage = true,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: RepositoryProvider.value(
            value: TimeTrackingRouteDependencies(
              reports: FakeReports(),
              overview: FakeOverview(),
              tracking: FakeTracking(),
              settings: settings,
              expenses: FakeExpensesRepository(),
              invoices: FakeInvoices(),
              registry: FakeAccountingRepository(sheets: const {}),
              firmBanks: FakeFirmBanks(),
              reportPrefs: MemoryReportPrefs(),
            ),
            child: TimeTrackingSettingsPanel(canManage: canManage),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String field, String value) async {
    await tap(tester, find.text(field).hitTestable());
    await tap(tester, find.text(value).hitTestable().last);
  }

  AppToolButton button(WidgetTester tester, String tooltip) =>
      tester.widget<AppToolButton>(
        find.ancestor(
          of: find.byTooltip(tooltip),
          matching: find.byType(AppToolButton),
        ),
      );

  testWidgets('task is added once the client and project are picked', (
    tester,
  ) async {
    await pump(tester);
    expect(button(tester, 'Новая задача').onPressed, isNull);
    await pick(tester, 'Выберите клиента', 'Акме Групп');
    await pick(tester, 'Выберите проект', 'A-1 · Сделка Альфа');
    expect(find.text('Переговоры'), findsOneWidget);

    await tap(tester, find.byTooltip('Новая задача'));
    await tester.enterText(find.byType(TextField).first, 'Экспертиза');
    await tap(tester, find.text('Сохранить'));
    expect(settings.tasks.single.name, 'Экспертиза');
    expect(settings.tasks.single.billingMode, 'hourly');
  });

  testWidgets('client picker can be searched', (tester) async {
    await pump(tester);
    await tap(tester, find.text('Выберите клиента').hitTestable());
    await tester.enterText(find.byType(TextField).hitTestable(), 'бета');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Акме Групп'), findsNothing);
    await tap(tester, find.text('Бета Банк').hitTestable());
    expect(find.text('Проектов нет'), findsOneWidget);
  });

  testWidgets('categories show the archive on demand and take new ones', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('Категории'));
    await pick(tester, 'Выберите клиента', 'Акме Групп');
    expect(find.text('Такси'), findsOneWidget);
    expect(find.text('Факс'), findsNothing);
    await tap(tester, find.byTooltip('Показать архивные').hitTestable());
    expect(find.text('Факс'), findsOneWidget);

    await tap(tester, find.byTooltip('Новая категория'));
    await tester.enterText(find.byType(TextField).hitTestable().first, 'Отель');
    await tap(tester, find.text('Сохранить'));
    expect(settings.categories.single.name, 'Отель');
  });

  testWidgets('teams are found by member and created', (tester) async {
    await pump(tester);
    await tap(tester, find.text('Команды'));
    expect(find.text('Налоги'), findsOneWidget);
    await tester.enterText(find.byType(TextField).hitTestable(), 'борис');
    await tester.pumpAndSettle();
    expect(find.text('Судебная практика'), findsOneWidget);
    expect(find.text('Налоги'), findsNothing);

    await tap(tester, find.byTooltip('Новая команда'));
    await tester.enterText(find.byType(TextField).hitTestable().first, 'M&A');
    await tap(tester, find.text('Сохранить'));
    expect(settings.teams.single.name, 'M&A');
    expect(settings.teams.single.partnerAuthUserId, 1);
  });

  testWidgets('viewer cannot add or edit', (tester) async {
    await pump(tester, canManage: false);
    expect(find.byTooltip('Новая задача'), findsNothing);
    expect(find.textContaining('Только просмотр'), findsOneWidget);
    await tap(tester, find.text('Команды'));
    expect(find.byTooltip('Новая команда'), findsNothing);
    expect(find.byTooltip('Изменить'), findsNothing);
  });

  testWidgets('failed load can be retried', (tester) async {
    settings.offline = true;
    await pump(tester);
    expect(find.text('Нет подключения к сети'), findsOneWidget);
    settings.offline = false;
    final banner = tester.widget<AppErrorBanner>(
      find.byType(AppErrorBanner).hitTestable(),
    );
    banner.onRetry!();
    await tester.pumpAndSettle();
    expect(find.text('Нет подключения к сети'), findsNothing);
    await pick(tester, 'Выберите клиента', 'Акме Групп');
    expect(find.text('Акме Групп'), findsOneWidget);
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(320, 640));
    for (final tab in ['Категории', 'Команды', 'Задачи']) {
      await tap(tester, find.text(tab));
      expect(tester.takeException(), isNull);
    }
  });
}
