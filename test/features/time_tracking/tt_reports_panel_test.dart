import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_partner_confirmation.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_filters.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/report_preview_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_reports_panel.dart';
import 'package:kosta_legal/features/time_tracking/time_tracking_composition.dart';

import '../accounting/accounting_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

void main() {
  late FakeReports reports;
  late FakeTracking tracking;
  late List<TtReportFile> saved;
  late List<int> counts;

  setUp(() {
    reports = FakeReports();
    tracking = FakeTracking();
    saved = [];
    counts = [];
  });

  ReportPreviewPage preview(ReportPreviewRequest? request, User user) =>
      ReportPreviewPage(
        reports: reports,
        tracking: tracking,
        settings: FakeTeams(),
        request: request,
        today: reportsToday,
        user: user,
      );

  Future<void> pump(
    WidgetTester tester, {
    User user = reportsPartner,
    TtReportFilters? filters,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: RepositoryProvider.value(
              value: TimeTrackingRouteDependencies(
                reports: reports,
                overview: FakeOverview(),
                tracking: tracking,
                settings: FakeTeams(),
                expenses: FakeExpensesRepository(),
                invoices: FakeInvoices(),
                registry: FakeAccountingRepository(),
                reportPrefs: MemoryReportPrefs()..saved = filters,
              ),
              child: TtReportsPanel(
                today: reportsToday,
                user: user,
                onPendingCountChanged: counts.add,
                save: (file) async {
                  saved.add(file);
                  return true;
                },
              ),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.timeTrackingNewInvoice,
          builder: (context, state) => Scaffold(
            body: Column(
              children: [
                Text('новый ${state.uri.queryParameters.values.join(' ')}'),
                TextButton(
                  onPressed: () => context.pop('inv9'),
                  child: const Text('готово'),
                ),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '${AppRoutes.timeTrackingInvoices}/:id',
          builder: (_, state) => Scaffold(
            appBar: AppBar(),
            body: Text('счёт ${state.pathParameters['id']}'),
          ),
        ),
        GoRoute(
          path: AppRoutes.timeTrackingReportPreview,
          builder: (_, state) => Scaffold(
            appBar: AppBar(),
            body: preview(state.extra as ReportPreviewRequest?, user),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  Future<void> pumpPreview(
    WidgetTester tester, {
    ReportPreviewRequest? request,
    User user = reportsPartner,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: preview(request, user))),
    );
    await tester.pumpAndSettle();
  }

  ReportPreviewRequest project({VoidCallback? onChanged}) =>
      ReportPreviewRequest(
        args: TtReportPreviewArgs(
          filters: TtReportFilters(anchor: reportsToday),
          projectId: 'p1',
          projectName: 'Сделка Альфа',
        ),
        onChanged: onChanged,
      );

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> openSection(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip('Раздел отчётов'));
    await tester.pumpAndSettle();
    await tapText(tester, name);
  }

  group('panel', () {
    testWidgets('shows totals and switches type and section', (tester) async {
      await pump(tester);
      expect(find.text('Декабрь 2026'), findsOneWidget);
      expect(find.text('Сделка Альфа'), findsOneWidget);
      expect(find.text('Акме Групп'), findsOneWidget);

      await openSection(tester, 'Недельные');
      expect(reports.queries.last.dateFrom, '2026-12-14');
      await tester.tap(find.byTooltip('Тип отчёта'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Расходы');
      expect(reports.queries.last.type, TtReportType.expenses);
      expect(tester.takeException(), isNull);
    });

    testWidgets('expands people and opens the entry log', (tester) async {
      await pump(tester);
      expect(find.text('Борис Юрист'), findsNothing);
      await tapText(tester, '1 сотрудник');
      await tapText(tester, 'Борис Юрист');
      expect(find.text('Анализ документов'), findsOneWidget);
      expect(find.text('Подготовка позиции по делу'), findsOneWidget);
    });

    testWidgets('sends a project to partners after a confirmation', (
      tester,
    ) async {
      await pump(tester);
      await tapText(tester, 'На согласование');
      expect(reports.calls, isEmpty);
      await tapText(tester, 'Отправить');
      expect(reports.calls, ['submit p1 2026-12-01 2026-12-31']);
      expect(find.text('На согласование'), findsNothing);
      expect(find.text('Нужна ваша подпись'), findsOneWidget);
      expect(find.textContaining('1 отчёт ждёт'), findsOneWidget);
      expect(counts.last, 1);
    });

    testWidgets('an employee cannot send reports', (tester) async {
      await pump(tester, user: reportsEmployee);
      expect(find.text('Сделка Альфа'), findsOneWidget);
      expect(find.text('На согласование'), findsNothing);
    });

    testWidgets('applies filters from the sheet', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Только мои проекты');
      await tapText(tester, 'Все сотрудники');
      await tapText(tester, 'Борис Юрист');
      await tapText(tester, 'Применить');
      await tapText(tester, 'Применить');
      expect(reports.queries.last.projectIds, ['p1']);
      expect(reports.queries.last.userIds, [2]);
    });

    testWidgets('search opens in place and closes clean', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('Поиск'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'нет такого');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Ничего не найдено'), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть поиск'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Сделка Альфа'), findsOneWidget);
    });

    testWidgets('review sections hide the report controls', (tester) async {
      reports.pending = [confirmation('a')];
      await pump(tester);
      await openSection(tester, 'На проверке');
      expect(find.byTooltip('Тип отчёта'), findsNothing);
      expect(find.byTooltip('Поиск'), findsNothing);
      await openSection(tester, 'Построение');
      expect(find.byTooltip('Тип отчёта'), findsOneWidget);
    });

    testWidgets('downloads a file', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('Скачать'));
      await tester.pumpAndSettle();
      await tapText(tester, 'CSV');
      expect(saved.single.name, 'report.csv');
      expect(find.text('Файл сохранён'), findsOneWidget);
    });

    testWidgets('shows a failure with a retry', (tester) async {
      reports.reportError = reportsOffline;
      await pump(tester);
      expect(find.text('Нет связи с сервером'), findsOneWidget);
      reports.reportError = null;
      await tapText(tester, 'Повторить');
      expect(find.text('Сделка Альфа'), findsOneWidget);
    });

    testWidgets('changes made in the preview refresh the list', (tester) async {
      await pump(tester);
      await tapText(tester, 'Сделка Альфа');
      expect(find.byType(ReportPreviewPage), findsOneWidget);
      await tapText(tester, 'На согласование');
      await tapText(tester, 'Отправить');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('1 отчёт ждёт'), findsOneWidget);
    });
  });

  group('review lists', () {
    testWidgets('signs a pending report', (tester) async {
      reports.pending = [confirmation('a')];
      await pump(tester);
      expect(counts.last, 1);
      await openSection(tester, 'На проверке');
      expect(find.text('0/1'), findsOneWidget);
      await tapText(tester, 'Подписать');
      await tapText(tester, 'Подписать');
      expect(reports.calls, ['confirm a']);
      expect(find.text('Нет отчётов на проверке'), findsOneWidget);
      expect(counts.last, 0);
    });

    testWidgets('changes priority and deletes from the menu', (tester) async {
      reports.pending = [confirmation('a')];
      await pump(tester);
      await openSection(tester, 'На проверке');
      await tester.tap(find.byTooltip('Действия'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Приоритет');
      await tapText(tester, 'Срочно');
      expect(reports.calls, ['priority a red']);

      await tester.tap(find.byTooltip('Действия'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Удалить отчёт');
      await tapText(tester, 'Удалить');
      expect(reports.calls.last, 'delete a');
    });

    testWidgets('an outsider sees neither delete nor priority', (tester) async {
      reports.pending = [confirmation('a')];
      await pump(tester, user: reportsEmployee);
      await tester.ensureVisible(find.text('На проверке').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('На проверке').first);
      await tester.pumpAndSettle();
      expect(find.text('Подписать'), findsNothing);
      await tester.tap(find.byTooltip('Действия'));
      await tester.pumpAndSettle();
      expect(find.text('Удалить отчёт'), findsNothing);
      expect(find.text('Приоритет'), findsNothing);
      expect(find.text('Скачать Excel'), findsOneWidget);
    });

    testWidgets('adds and edits comments', (tester) async {
      reports
        ..pending = [confirmation('a', comments: 1)]
        ..comments = {
          'a': const [
            TtReportComment(
              id: 'c1',
              authorId: 1,
              text: 'Проверьте ставку',
              createdAt: '2026-12-17T09:00:00Z',
            ),
          ],
        };
      await pump(tester);
      await openSection(tester, 'На проверке');
      await tapText(tester, '1');
      expect(find.text('Проверьте ставку'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Исправил');
      await tester.tap(find.byTooltip('Отправить'));
      await tester.pumpAndSettle();
      expect(reports.calls, ['comment a Исправил']);
      await tester.tap(find.byTooltip('Изменить').first);
      await tester.pumpAndSettle();
      expect(find.text('Правка комментария'), findsOneWidget);
      await tester.tap(find.byTooltip('Сохранить'));
      await tester.pumpAndSettle();
      expect(reports.calls.last, startsWith('edit a'));
    });

    testWidgets('archive folds reports into months', (tester) async {
      reports.confirmed = [
        for (final (id, name, to) in [
          ('a', 'Сделка Альфа', '2026-11-30'),
          ('b', 'Спор Бета', '2025-03-31'),
        ])
          confirmation(
            id,
            name: name,
            to: to,
            status: 'fully_confirmed',
            signed: const [3],
            waiting: const [],
          ),
      ];
      await pump(tester);
      await openSection(tester, 'Подтверждённые');
      await tapText(tester, 'Архив по месяцам');
      expect(find.text('2025'), findsOneWidget);
      expect(find.text('Спор Бета'), findsNothing);
      await tapText(tester, 'Март');
      expect(find.text('Спор Бета'), findsOneWidget);
      expect(find.text('Сделка Альфа'), findsNothing);
      await tapText(tester, 'Март');
      expect(find.text('Спор Бета'), findsNothing);
      await tester.enterText(find.byType(TextField), 'альфа');
      await tester.pumpAndSettle();
      expect(find.text('Сделка Альфа'), findsOneWidget);
      expect(find.text('Март'), findsNothing);
    });

    testWidgets('menu opens the history and the invoice', (tester) async {
      reports.confirmed = [
        for (final (id, invoice) in [('a', ''), ('b', 'inv7')])
          confirmation(
            id,
            status: 'fully_confirmed',
            signed: const [3],
            waiting: const [],
            invoiceId: invoice,
          ),
      ];
      await pump(tester);
      await openSection(tester, 'Подтверждённые');
      await tester.tap(find.byTooltip('Действия').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'История проверки');
      expect(reports.calls, ['history a']);
      expect(find.text('Событий пока нет'), findsOneWidget);
      await tester.tapAt(const Offset(200, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Действия').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'Создать счёт');
      expect(find.text('новый p1 2026-12-01 2026-12-31'), findsOneWidget);
      await tapText(tester, 'готово');
      expect(find.text('счёт inv9'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Действия').last);
      await tester.pumpAndSettle();
      await tapText(tester, 'Открыть счёт');
      expect(find.text('счёт inv7'), findsOneWidget);
    });

    testWidgets('revokes a signature of a confirmed report', (tester) async {
      reports.confirmed = [
        confirmation(
          'a',
          status: 'fully_confirmed',
          signed: const [3],
          waiting: const [],
        ),
      ];
      await pump(tester);
      await openSection(tester, 'Подтверждённые');
      expect(find.text('Подтверждён'), findsOneWidget);
      await tapText(tester, '1/1');
      expect(find.text('Вера Партнёр'), findsOneWidget);
      await tapText(tester, 'Отозвать');
      await tapText(tester, 'Отозвать');
      expect(reports.calls, ['revoke a 3']);
    });

    testWidgets('a report with an invoice cannot be deleted', (tester) async {
      reports.confirmed = [
        confirmation('a', status: 'fully_confirmed', invoiceId: 'i1'),
      ];
      await pump(tester);
      await openSection(tester, 'Подтверждённые');
      await tester.tap(find.byTooltip('Действия'));
      await tester.pumpAndSettle();
      expect(find.text('По отчёту выставлен счёт'), findsOneWidget);
      await tester.tap(find.text('Удалить отчёт'));
      await tester.pumpAndSettle();
      expect(reports.calls, isEmpty);
    });
  });

  group('preview', () {
    testWidgets('opens the current month without arguments', (tester) async {
      await pumpPreview(tester);
      expect(find.text('Выбрать проект'), findsOneWidget);
      expect(find.text('Анализ документов'), findsOneWidget);
      expect(find.text('16 дек 2026, ср'), findsOneWidget);
      expect(find.text('На согласование'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('picks a project and offers to send it', (tester) async {
      await pumpPreview(tester);
      await tapText(tester, 'Выбрать проект');
      await tapText(tester, 'Сделка Альфа');
      expect(reports.queries.last.projectIds, ['p1']);
      expect(find.text('На согласование'), findsOneWidget);
      await tester.tap(find.byTooltip('Убрать фильтр'));
      await tester.pumpAndSettle();
      expect(reports.queries.last.projectIds, isEmpty);
      expect(find.text('Выбрать проект'), findsOneWidget);
    });

    testWidgets('filters by project and team in one sheet', (tester) async {
      await pumpPreview(tester);
      final calls = reports.queries.length;
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Все проекты');
      await tapText(tester, 'Сделка Альфа');
      await tapText(tester, 'Все команды');
      await tapText(tester, 'Судебная практика');
      await tapText(tester, 'Применить');
      expect(reports.queries.last.projectIds, ['p1']);
      expect(reports.queries.last.userIds, [1, 2]);
      expect(reports.queries, hasLength(calls + 2));
    });

    testWidgets('the menu switches the view and the tools stay in place', (
      tester,
    ) async {
      reports.rows = [
        reportRow(
          entries: [
            for (var i = 0; i < 40; i++) reportEntry('e$i', note: 'Запись $i'),
          ],
        ),
      ];
      await pumpPreview(tester, request: project());
      expect(find.textContaining('Ставка'), findsNothing);
      await tester.tap(find.byTooltip('Действия'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Подробный вид');
      expect(find.textContaining('Ставка'), findsWidgets);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Декабрь 2026').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Фильтры').hitTestable(), findsOneWidget);
    });

    testWidgets('searches entries and marks duplicates', (tester) async {
      reports.rows = [
        reportRow(
          entries: [
            reportEntry('a'),
            reportEntry('b'),
            reportEntry('c', task: 'Переговоры', hours: 1),
          ],
        ),
      ];
      await pumpPreview(tester, request: project());
      expect(find.text('Дубль'), findsNWidgets(2));
      await tester.enterText(find.byType(TextField).first, 'перегов');
      await tester.pumpAndSettle();
      expect(find.textContaining('1 запись'), findsOneWidget);
      expect(find.text('Анализ документов'), findsNothing);
    });

    testWidgets('deletes an entry and tells the list', (tester) async {
      var changed = 0;
      await pumpPreview(tester, request: project(onChanged: () => changed++));
      await tapText(tester, 'Анализ документов');
      await tapText(tester, 'Удалить');
      expect(find.text('Удалить запись?'), findsOneWidget);
      await tapText(tester, 'Удалить');
      expect(tracking.calls, ['delete 2 p1-e1']);
      expect(changed, greaterThan(0));
    });

    testWidgets('edits without rewriting untouched hours', (tester) async {
      await pumpPreview(tester, request: project());
      await tapText(tester, 'Анализ документов');
      await tapText(tester, 'Изменить');
      expect(tracking.calls, ['projects 2']);
      await tapText(tester, 'Обновить');
      expect(tracking.patched.single.entryId, 'p1-e1');
      expect(tracking.patched.single.durationSeconds, isNull);
    });

    testWidgets('passes an entry to another employee', (tester) async {
      await pumpPreview(tester, request: project());
      await tapText(tester, 'Анализ документов');
      await tapText(tester, 'Передать сотруднику');
      await tapText(tester, 'Вера Партнёр');
      expect(tracking.calls, ['create 3']);
      expect(reports.calls, ['release 2 p1-e1']);
    });

    testWidgets('sets a colour', (tester) async {
      reports.scopes = {'#FFF2CC': 'Судебные заседания'};
      await pumpPreview(tester, request: project());
      await tapText(tester, 'Анализ документов');
      await tapText(tester, 'Цвет');
      await tapText(tester, 'Судебные заседания');
      expect(reports.calls, ['color 2 p1-e1 #FFF2CC']);
    });

    testWidgets('explains why a foreign entry is locked', (tester) async {
      await pumpPreview(tester, request: project(), user: reportsEmployee);
      await tapText(tester, 'Анализ документов');
      expect(
        find.text('Чужие записи меняет менеджер или партнёр'),
        findsOneWidget,
      );
      expect(find.text('Передать сотруднику'), findsNothing);
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      expect(tracking.calls, isEmpty);
    });

    testWidgets('a confirmed report cannot be changed', (tester) async {
      await pumpPreview(
        tester,
        request: ReportPreviewRequest(
          args: TtReportPreviewArgs.ofConfirmation(
            confirmation('a', status: 'fully_confirmed', signed: const [1]),
          ),
        ),
      );
      expect(find.textContaining('нельзя менять'), findsOneWidget);
      expect(find.byTooltip('Добавить запись'), findsNothing);
      expect(find.text('Подтверждён'), findsOneWidget);
      await tapText(tester, 'Анализ документов');
      expect(find.text('Изменить'), findsNothing);
    });

    testWidgets('fits a narrow phone with large text', (tester) async {
      await pumpPreview(tester, request: project());
      tester.view.physicalSize = const Size(320, 700);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
