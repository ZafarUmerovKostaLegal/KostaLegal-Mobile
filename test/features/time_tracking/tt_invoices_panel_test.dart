import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';
import 'package:kosta_legal/features/accounting/presentation/bloc/invoice_registry_cubit.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/tt_invoice_create_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/tt_invoice_detail_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_invoices_panel.dart';
import 'package:kosta_legal/features/time_tracking/time_tracking_composition.dart';

import '../accounting/accounting_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

const _systemRow = {
  'id': 'sys-i1',
  'seqNo': '1',
  'billedTo': 'Акме Групп',
  'currency': 'USD',
  'amount': '1000',
  'advanceFee': '100',
  'clientNumber': 'INV-1',
  'statusNote': 'Отправлен',
  'issueDate': '2026-12-01',
};

void main() {
  late FakeInvoices invoices;
  late FakeAccountingRepository registry;
  late FakeReports reports;
  late List<TtReportFile> saved;

  setUp(() {
    InvoiceRegistryCubit.resetMemory();
    invoices = FakeInvoices();
    registry = FakeAccountingRepository(
      sheets: {
        '2026': sampleRows,
        registrySystemYear: const [_systemRow],
      },
    );
    reports = FakeReports()
      ..confirmed = [confirmation('c1', status: 'fully_confirmed')];
    saved = [];
  });

  Future<void> pump(
    WidgetTester tester, {
    String at = '/',
    Size size = const Size(400, 1500),
    VoidCallback? onOpenReports,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: RepositoryProvider.value(
              value: TimeTrackingRouteDependencies(
                reports: reports,
                overview: FakeOverview(),
                tracking: FakeTracking(),
                settings: FakeTeams(),
                expenses: FakeExpensesRepository(),
                invoices: invoices,
                registry: registry,
                reportPrefs: MemoryReportPrefs(),
              ),
              child: TtInvoicesPanel(onOpenReports: onOpenReports),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.timeTrackingNewInvoice,
          builder: (_, _) => Scaffold(
            body: TtInvoiceCreatePage(
              invoices: invoices,
              reports: reports,
              today: reportsToday,
            ),
          ),
        ),
        GoRoute(
          path: '${AppRoutes.timeTrackingInvoices}/:id',
          builder: (_, state) => Scaffold(
            body: TtInvoiceDetailPage(
              invoiceId: state.pathParameters['id']!,
              invoices: invoices,
              save: (file) async {
                saved.add(file);
                return true;
              },
              pickPdf: () async => const TtLocalPdf(
                path: 'new.pdf',
                name: 'new.pdf',
                sizeBytes: 10,
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    for (var i = 0; i < 4; i++) {
      await tester.pumpAndSettle();
    }
  }

  Future<void> openSection(WidgetTester tester, String name) async {
    await tap(tester, find.byTooltip('Раздел счетов'));
    await tap(tester, find.text(name));
  }

  String detail([String id = 'i1']) => AppRoutes.timeTrackingInvoicePath(id);

  group('drafts', () {
    testWidgets('card shows the client, project and amount', (tester) async {
      await pump(tester);
      expect(find.text('Акме Групп'), findsOneWidget);
      expect(find.text('Сделка Альфа'), findsOneWidget);
      expect(find.textContaining('INV-2026-0147'), findsOneWidget);
      expect(find.text('1 черновик'), findsOneWidget);
    });

    testWidgets('delete asks first', (tester) async {
      await pump(tester);
      await tap(tester, find.byTooltip('Удалить черновик'));
      expect(invoices.calls, isEmpty);
      await tap(tester, find.text('Удалить'));
      expect(invoices.calls, [('delete', 'i1')]);
      expect(find.text('Черновиков нет'), findsOneWidget);
    });

    testWidgets('unsigned period leads to the reports', (tester) async {
      invoices.blocked = true;
      var opened = 0;
      await pump(tester, onOpenReports: () => opened++);
      await tap(tester, find.text('Открыть отчёты'));
      expect(opened, 1);
    });

    testWidgets('list is refreshed after the card is closed', (tester) async {
      await pump(tester);
      await tap(tester, find.text('Акме Групп'));
      expect(find.byType(TtInvoiceDetailPage), findsOneWidget);
      GoRouter.of(tester.element(find.byType(TtInvoiceDetailPage))).pop();
      await tester.pumpAndSettle();
      expect(invoices.listed, hasLength(2));
    });

    testWidgets('all filters are visible, picked and cleared in place', (
      tester,
    ) async {
      await pump(tester, size: const Size(360, 1500));
      for (final label in ['Все клиенты', 'Все проекты', 'Дата счёта']) {
        expect(find.text(label).hitTestable(), findsOneWidget);
      }
      expect(find.byTooltip('Очистить'), findsNothing);
      await tap(tester, find.text('Все проекты'));
      await tap(tester, find.text('Сделка Альфа').last);
      expect(find.text('Все проекты'), findsNothing);
      await tap(tester, find.byTooltip('Очистить').last);
      expect(find.text('Все проекты'), findsOneWidget);
    });

    testWidgets('new invoice button stays above the bottom bar', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(bottom: 96);
      await pump(tester, size: const Size(400, 800));
      final button = tester.getRect(find.byTooltip('Новый счёт'));
      expect(button.bottom, lessThanOrEqualTo(800 - 96));
    });

    testWidgets('fits a narrow phone with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, size: const Size(320, 640));
      expect(tester.takeException(), isNull);
      await openSection(tester, 'Статистика');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('statistics show both sources', (tester) async {
    await pump(tester);
    await openSection(tester, 'Статистика');
    expect(find.textContaining('48'), findsWidgets);
    expect(find.text('AAA'), findsOneWidget);
    await tap(tester, find.text('Система'));
    expect(registry.requested, contains(registrySystemYear));
  });

  group('registry', () {
    Future<void> openSystem(WidgetTester tester) async {
      await pump(tester);
      await openSection(tester, 'Реестр');
      if (find.text('INV-1').evaluate().isEmpty &&
          find.textContaining('INV-1').evaluate().isEmpty) {
        await tap(tester, find.text('2026 (система)'));
      }
      await tap(tester, find.text('Акме Групп').last);
    }

    testWidgets('payment writes only the difference', (tester) async {
      await openSystem(tester);
      await tap(tester, find.text('Фактическая оплата').first);
      await tester.enterText(find.byType(TextField).last, '350');
      await tap(tester, find.text('Далее'));
      expect(find.textContaining('250.00 USD'), findsOneWidget);
      await tap(tester, find.text('Записать'));
      expect(invoices.payments.single.amount, 250);
      expect(invoices.payments.single.note, 'Внесено в реестре инвойсов');
    });

    testWidgets('payment cannot be reduced', (tester) async {
      await openSystem(tester);
      await tap(tester, find.text('Фактическая оплата').first);
      await tester.enterText(find.byType(TextField).last, '50');
      await tap(tester, find.text('Далее'));
      expect(invoices.payments, isEmpty);
      expect(find.textContaining('Уменьшить оплату'), findsOneWidget);
    });

    testWidgets('status changes after a confirmation', (tester) async {
      await openSystem(tester);
      await tap(tester, find.text('Сменить статус'));
      await tap(tester, find.text('Оплачен').last);
      expect(invoices.calls, isEmpty);
      await tap(tester, find.text('Сменить'));
      expect(invoices.calls, [('status', 'i1', 'Оплачен')]);
    });

    testWidgets('client name is changed only in the registry', (tester) async {
      await openSystem(tester);
      await tap(tester, find.text('Название клиента'));
      await tester.enterText(find.byType(TextField).last, 'Acme Group');
      await tap(tester, find.text('Сохранить'));
      expect(registry.edits, [
        [
          'name',
          ['i1'],
          'Acme Group',
        ],
      ]);
    });

    testWidgets('new manual row needs a client', (tester) async {
      await pump(tester);
      await openSection(tester, 'Реестр');
      if (find.text('Добавить строку').evaluate().isEmpty) {
        await tap(tester, find.text('2026'));
      }
      await tap(tester, find.text('Добавить строку'));
      await tap(tester, find.text('Добавить'));
      expect(find.text('Укажите, кому выставлен счёт'), findsOneWidget);
      expect(registry.edits, isEmpty);
      await tester.enterText(find.byType(TextField).at(2), 'Новый клиент');
      await tap(tester, find.text('Добавить'));
      final call = registry.edits.single! as List;
      expect(call.first, 'create');
      expect((call.last as Map)['billedTo'], 'Новый клиент');
      expect((call.last as Map)['currency'], 'USD');
      expect((call.last as Map)['statusNote'], 'Черновик');
    });
  });

  group('card', () {
    testWidgets('draft is marked as sent after a warning', (tester) async {
      invoices.onAction = (_, _) => sampleInvoice(status: TtInvoiceStatus.sent);
      await pump(tester, at: detail());
      await tap(tester, find.text('Отметить отправленным'));
      expect(
        find.textContaining('Письмо клиенту приложение не отправляет'),
        findsOneWidget,
      );
      await tap(tester, find.text('Отметить'));
      expect(invoices.calls, [('sent', 'i1')]);
      expect(find.text('Оплачено полностью'), findsOneWidget);
    });

    testWidgets('partial payment cannot exceed the balance', (tester) async {
      invoices.invoices = [sampleInvoice(status: TtInvoiceStatus.sent)];
      await pump(tester, at: detail());
      await tap(tester, find.byTooltip('Действия'));
      await tap(tester, find.text('Частичная оплата'));
      await tester.enterText(find.byType(TextField).first, '9000');
      await tap(tester, find.text('Записать'));
      expect(find.textContaining('Сумма больше остатка'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '850');
      await tap(tester, find.text('Записать'));
      expect(invoices.payments.single.amount, 850);
    });

    testWidgets('draft is edited in a sheet', (tester) async {
      await pump(tester, at: detail());
      await tap(tester, find.byTooltip('Действия'));
      await tap(tester, find.text('Изменить черновик'));
      await tester.enterText(find.byType(TextField).first, '120');
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Налог — число от 0 до 100'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, '12');
      await tap(tester, find.text('Сохранить'));
      expect(invoices.edits.single.taxPercent, 12);
    });

    testWidgets('canceled invoice can be restored or deleted', (tester) async {
      invoices.invoices = [sampleInvoice(status: TtInvoiceStatus.canceled)];
      await pump(tester, at: detail());
      expect(find.text('Восстановить счёт'), findsOneWidget);
      await tap(tester, find.byTooltip('Действия'));
      await tap(tester, find.text('Удалить отменённый'));
      expect(find.textContaining('связанные платежи'), findsOneWidget);
    });

    testWidgets('pdf is downloaded and replaced', (tester) async {
      invoices.pdf = const TtInvoicePdf(id: 'f1', fileName: 'счёт.pdf');
      await pump(tester, at: detail());
      await tap(tester, find.byTooltip('Скачать PDF'));
      expect(saved.single.name, 'счёт.pdf');
      await tap(tester, find.byTooltip('Заменить PDF'));
      await tap(tester, find.text('Заменить'));
      expect(find.text('new.pdf'), findsOneWidget);
    });

    testWidgets('payment document is requested', (tester) async {
      invoices.invoices = [
        sampleInvoice(
          status: TtInvoiceStatus.paid,
          paid: 4850,
          needsDocument: true,
        ),
      ];
      await pump(tester, at: detail());
      await tap(tester, find.text('Указать документ'));
      await tester.enterText(find.byType(TextField).last, 'PP-77');
      await tap(tester, find.text('Сохранить'));
      expect(invoices.calls, [('document', 'i1', 'PP-77')]);
    });

    testWidgets('load error can be retried', (tester) async {
      invoices.loadError = Exception('x');
      await pump(tester, at: detail());
      invoices.loadError = null;
      await tap(tester, find.text('Повторить'));
      expect(find.text('INV-2026-0147'), findsOneWidget);
    });
  });

  group('new invoice', () {
    Future<void> choose(WidgetTester tester, String project) async {
      await tap(tester, find.text('Выберите проект'));
      await tap(tester, find.textContaining(project).last);
    }

    testWidgets('created draft opens and the list is updated', (tester) async {
      await pump(tester);
      await tap(tester, find.byTooltip('Новый счёт'));
      await tap(tester, find.text('По одному проекту'));
      await choose(tester, 'Сделка Альфа');
      expect(find.textContaining('Время · 2 из 2'), findsOneWidget);
      expect(find.textContaining('Расходы · 1 из 1'), findsOneWidget);
      await tap(tester, find.textContaining('Встреча с клиентом'));
      expect(find.textContaining('Время · 1 из 2'), findsOneWidget);
      await tap(tester, find.text('Создать счёт'));
      expect(invoices.drafts.single.timeIds, ['t1']);
      expect(find.byType(TtInvoiceDetailPage), findsOneWidget);
    });

    testWidgets('own amount starts with a ready service', (tester) async {
      await pump(tester, at: AppRoutes.timeTrackingNewInvoice);
      await choose(tester, 'Сделка Альфа');
      await tap(tester, find.text('Выставить свою сумму'));
      expect(
        find.text('Юридические услуги, оказанные в декабре 2026 года'),
        findsOneWidget,
      );
      await tap(tester, find.text('Добавить пункт'));
      expect(find.text('Пункт 2'), findsOneWidget);
      await tap(tester, find.byTooltip('Удалить пункт').last);
      await tap(tester, find.text('Создать счёт'));
      expect(invoices.drafts.single.services.single.amount, 1100);
    });

    testWidgets('unpaid expenses are listed', (tester) async {
      invoices.blocking = const [
        TtBlockingExpense(id: 'E-17', status: 'approved', amountUzs: 100000),
      ];
      await pump(tester, at: AppRoutes.timeTrackingNewInvoice);
      await choose(tester, 'Сделка Альфа');
      expect(find.textContaining('E-17, одобрен'), findsOneWidget);
    });

    testWidgets('unsigned report explains what to do', (tester) async {
      reports.confirmed = [];
      await pump(tester, at: AppRoutes.timeTrackingNewInvoice);
      await choose(tester, 'Сделка Альфа');
      expect(find.text('Нет полностью подписанного отчёта'), findsOneWidget);
      await tap(tester, find.text('Этот счёт — без всех подписей'));
      expect(find.text('Нет полностью подписанного отчёта'), findsNothing);
      expect(find.textContaining('Время · 2 из 2'), findsOneWidget);
    });

    testWidgets('fits a narrow phone with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(
        tester,
        at: AppRoutes.timeTrackingNewInvoice,
        size: const Size(320, 640),
      );
      await choose(tester, 'Сделка Альфа');
      expect(tester.takeException(), isNull);
      await pump(tester, at: detail(), size: const Size(320, 640));
      expect(tester.takeException(), isNull);
    });
  });
}
