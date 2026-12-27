import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_projects.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/project_detail_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/tt_project_form_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_clients_panel.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_projects_panel.dart';

import 'tt_projects_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late ProjectsFakes fakes;

  setUp(() => fakes = ProjectsFakes());

  Future<void> open(
    WidgetTester tester,
    String location, {
    bool canManage = true,
    bool canSeeInvoices = true,
    Size size = const Size(360, 780),
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/clients',
          builder: (_, _) => Scaffold(
            body: TtClientsPanel(canManage: canManage, env: fakes.env),
          ),
        ),
        GoRoute(
          path: '/projects',
          builder: (_, _) => Scaffold(
            body: TtProjectsPanel(canManage: canManage, env: fakes.env),
          ),
        ),
        GoRoute(
          path: AppRoutes.timeTracking,
          builder: (_, _) => const Scaffold(body: Text('Учёт времени')),
        ),
        GoRoute(
          path: AppRoutes.timeTrackingNewProject,
          builder: (_, state) => ProjectFormPage(
            env: fakes.env,
            clientId: state.uri.queryParameters[AppRoutes.clientParam],
          ),
        ),
        GoRoute(
          path: '${AppRoutes.timeTracking}/project/:id',
          builder: (_, state) => ProjectDetailPage(
            projectId: state.pathParameters['id']!,
            clientId: state.uri.queryParameters[AppRoutes.clientParam],
            env: fakes.env,
            canManage: canManage,
            canSeeInvoices: canSeeInvoices,
          ),
        ),
        GoRoute(
          path: '${AppRoutes.timeTrackingInvoices}/:id',
          builder: (_, state) =>
              Scaffold(body: Text('Счёт ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        key: UniqueKey(),
        theme: AppTheme.light,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String key, String text) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.enterText(finder, text);
    await tester.pumpAndSettle();
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    group('${platform.name}:', () {
      testWidgets('clients are searched and split by archive', (tester) async {
        await open(tester, '/clients');
        expect(find.text('Альфа Групп'), findsOneWidget);
        expect(find.textContaining('Проектов: 2'), findsNWidgets(2));
        await tester.enterText(find.byType(TextField), 'навои');
        await tester.pumpAndSettle();
        expect(find.text('Бета Банк'), findsNothing);
        await tap(tester, find.text('Архив · 1'));
        expect(find.text('Никого не нашли'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '');
        await tester.pumpAndSettle();
        expect(find.text('Старый клиент'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('a new client needs only a name', (tester) async {
        await open(tester, '/clients');
        await tap(tester, find.byTooltip('Новый клиент'));
        await tap(tester, find.text('Добавить'));
        expect(find.text('Введите название клиента'), findsOneWidget);
        await enter(tester, 'client-Название', 'Гамма');
        await enter(tester, 'client-Налог, %', '120');
        await tap(tester, find.text('Добавить'));
        expect(find.textContaining('от 0 до 100'), findsOneWidget);
        await enter(tester, 'client-Налог, %', '12');
        fakes.repository.failures['createClient'] = 'Нет связи';
        await tap(tester, find.text('Добавить'));
        expect(find.text('Нет связи'), findsOneWidget);
        fakes.repository.failures.clear();
        await tap(tester, find.text('Добавить'));
        expect(find.text('Гамма'), findsOneWidget);
        expect(fakes.repository.savedClient?.tax, 12);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('a client shows contacts and projects', (tester) async {
        await open(tester, '/clients');
        await tap(tester, find.text('Альфа Групп'));
        expect(find.text('Ольга Ким'), findsOneWidget);
        expect(find.text('Сделка с активами'), findsOneWidget);
        expect(find.text('Нельзя, пока у клиента есть проекты'), findsOne);
        await tap(tester, find.text('Иван Ли'));
        await enter(tester, 'contact-name', 'Иван Петров');
        await tap(tester, find.text('Сохранить'));
        expect(
          fakes.repository.savedContact,
          const ClientContact(id: 'c1', name: 'Иван Петров', phone: '+998 1'),
        );
        await tap(tester, find.text('В архив'));
        await tap(tester, find.text('В архив').last);
        expect(fakes.repository.calls, contains('archiveClient alpha true'));
        expect(find.text('Добавить контакт'), findsNothing);
        await tap(tester, find.text('Вернуть из архива'));
        await tap(tester, find.text('Сделка с активами'));
        expect(find.text('KL-SDSA-02/01'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('without rights nothing can be changed', (tester) async {
        await open(tester, '/clients', canManage: false);
        expect(find.byTooltip('Новый клиент'), findsNothing);
        await tap(tester, find.text('Альфа Групп'));
        for (final label in [
          'Изменить данные',
          'В архив',
          'Удалить клиента',
          'Новый проект',
          'Добавить контакт',
        ]) {
          expect(find.text(label), findsNothing, reason: label);
        }
        await open(tester, '/projects', canManage: false);
        expect(find.byTooltip('Новый проект'), findsNothing);
        await open(
          tester,
          AppRoutes.projectDetailPath('deal'),
          canManage: false,
          canSeeInvoices: false,
        );
        expect(find.byTooltip('Действия'), findsNothing);
        expect(find.text('Счета'), findsNothing);
        expect(find.text('Не выставлено в счетах'), findsNothing);
      }, variant: variant);

      testWidgets('projects by state, budget and filter', (tester) async {
        await open(tester, '/projects');
        expect(find.textContaining('Израсходовано 3'), findsOneWidget);
        expect(find.text('Учтено 3:30 ч'), findsOneWidget);
        expect(find.text('Судебный спор'), findsNothing);
        await tap(tester, find.text('На паузе · 1'));
        expect(find.text('Судебный спор'), findsOneWidget);
        await tap(tester, find.byTooltip('Фильтр'));
        await tap(tester, find.text('Все клиенты'));
        await tap(tester, find.text('Бета Банк'));
        await tap(tester, find.text('Показать'));
        expect(find.text('Ничего не нашли'), findsOneWidget);
        await tap(tester, find.byTooltip('Фильтр'));
        await tap(tester, find.text('Сбросить'));
        expect(find.text('Судебный спор'), findsOneWidget);
        await tap(tester, find.text('Судебный спор'));
        expect(find.byTooltip('Действия'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('the project page shows the dashboard', (tester) async {
        await open(tester, AppRoutes.projectDetailPath('deal'));
        expect(find.text('12:30'), findsOneWidget);
        expect(find.textContaining('Перерасход 600'), findsOneWidget);
        expect(find.textContaining('Остаток 30:00'), findsOneWidget);
        await tap(tester, find.byKey(const ValueKey('bar-1')));
        expect(find.textContaining('оплачиваемых 6:00'), findsOneWidget);
        await tap(tester, find.text('Команда'));
        expect(find.textContaining('оплачиваемых 10:00'), findsOneWidget);
        await tap(tester, find.text('Счета'));
        await tap(tester, find.text('Оплачен'));
        expect(find.text('Счёт inv1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('periods reload the dashboard', (tester) async {
        await open(tester, AppRoutes.projectDetailPath('deal'));
        await tap(tester, find.byTooltip('Готовые периоды'));
        await tap(tester, find.text('Этот год'));
        expect(
          fakes.repository.calls.last,
          'dashboard deal 2026-01-01 2026-12-31',
        );
      }, variant: variant);

      testWidgets('project actions', (tester) async {
        await open(tester, AppRoutes.projectDetailPath('court'));
        await tap(tester, find.byTooltip('Действия'));
        await tap(tester, find.text('Снять с паузы'));
        expect(fakes.repository.calls, contains('pause court false'));
        await tap(tester, find.byTooltip('Действия'));
        await tap(tester, find.text('Удалить'));
        await tap(tester, find.text('Удалить').last);
        expect(fakes.repository.calls, contains('deleteProject court'));
        expect(find.text('Учёт времени'), findsOneWidget);
        await tester.pumpAndSettle(const Duration(seconds: 5));
      }, variant: variant);

      testWidgets('creates a project and opens it', (tester) async {
        await open(tester, '/projects');
        await tap(tester, find.byTooltip('Новый проект'));
        await tap(tester, find.text('Создать проект'));
        expect(find.text('Выберите клиента'), findsNWidgets(2));
        await tap(tester, find.text('Выберите клиента').first);
        expect(find.text('Старый клиент'), findsNothing);
        await tap(tester, find.text('Альфа Групп'));
        await enter(tester, 'project-name', 'Налоговый спор');
        expect(find.text('KL-NLSP-02/02'), findsOneWidget);
        await tap(tester, find.text('Добавить сотрудников'));
        expect(find.text('Служебный'), findsNothing);
        await tap(tester, find.text('Пётр Партнёр'));
        await tap(tester, find.text('Добавить · 1'));
        expect(find.textContaining('хотя бы один партнёр'), findsNothing);
        await tap(tester, find.byKey(const ValueKey('member-3')));
        await enter(tester, 'member-rate', '250');
        await tap(tester, find.text('Готово'));
        await tap(tester, find.text('Создать проект'));
        expect(fakes.repository.savedForm?.code, 'KL-NLSP-02/02');
        expect(fakes.repository.savedMembers, const [NewProjectMember(3, 250)]);
        expect(find.byType(ProjectDetailPage), findsOneWidget);
        expect(find.text('Налоговый спор'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('a typed code is kept and bad numbers stop saving', (
        tester,
      ) async {
        await open(tester, AppRoutes.newProjectPath(clientId: 'alpha'));
        await enter(tester, 'project-code', 'MY-1');
        await enter(tester, 'project-name', 'Проект');
        expect(find.text('MY-1'), findsOneWidget);
        await enter(tester, 'project-progressAmount', 'много');
        await tap(tester, find.text('Создать проект'));
        expect(find.textContaining('введите число'), findsOneWidget);
        expect(fakes.repository.savedForm, isNull);
        await enter(tester, 'project-progressAmount', '1 000');
        await tap(tester, find.text('Создать проект'));
        expect(fakes.repository.savedForm?.progressAmount, 1000);
      }, variant: variant);

      testWidgets('a form can be retried or left while loading', (
        tester,
      ) async {
        fakes.repository.failures['clients'] = 'Нет связи';
        await open(tester, AppRoutes.newProjectPath());
        expect(find.text('Нет связи'), findsOneWidget);
        await tap(tester, find.text('Создать проект'));
        expect(fakes.repository.savedForm, isNull);
        fakes.repository.failures.clear();
        await tap(tester, find.text('Повторить'));
        expect(find.text('Нет связи'), findsNothing);
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: AppTheme.light,
            home: ProjectFormPage(env: fakes.env),
          ),
          phase: EnginePhase.build,
        );
        expect(find.byKey(const ValueKey('project-name')), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('edits a project and asks before leaving', (tester) async {
        await open(tester, AppRoutes.projectDetailPath('deal'));
        await tap(tester, find.byTooltip('Действия'));
        await tap(tester, find.text('Изменить'));
        expect(find.text('Изменить проект'), findsOneWidget);
        await enter(tester, 'project-name', 'Новое имя');
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Выйти без сохранения?'), findsOneWidget);
        await tap(tester, find.text('Остаться'));
        await tap(tester, find.text('Сохранить'));
        expect(fakes.repository.savedForm?.name, 'Новое имя');
        expect(find.text('Изменить проект'), findsNothing);
        await tap(tester, find.byTooltip('Действия'));
        await tap(tester, find.text('Изменить'));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Изменить проект'), findsNothing);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('large text and a wide screen fit', (tester) async {
        for (final (size, scale) in const [
          (Size(320, 640), 1.6),
          (Size(1024, 768), 1.0),
        ]) {
          for (final location in [
            '/clients',
            '/projects',
            AppRoutes.projectDetailPath('deal'),
            AppRoutes.newProjectPath(clientId: 'alpha'),
          ]) {
            await open(tester, location, size: size, scale: scale);
            expect(tester.takeException(), isNull, reason: '$location $size');
          }
        }
      }, variant: variant);
    });
  }
}
