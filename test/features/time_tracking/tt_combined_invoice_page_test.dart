import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/file_manager/presentation/pages/file_viewer_page.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_combined_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice_document.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice_print_options.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/tt_combined_invoice_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/tt_invoice_detail_page.dart';

import 'tt_combined_test_support.dart';
import 'tt_firm_banks_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

void main() {
  late FakeInvoices invoices;
  late FakeReports reports;
  late MemoryTemplates templates;
  late FakePrinter printer;

  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  setUp(() {
    invoices = FakeInvoices(
      directory: const TtInvoiceDirectory(
        clients: [
          TtInvoiceClient(id: 'k1', name: 'Акме Групп', currency: 'USD'),
          TtInvoiceClient(id: 'k2', name: 'Бета Инвест', currency: 'USD'),
        ],
        projects: [alphaProject, retainerProject],
      ),
    );
    invoices.timeOf['p1'] = [unbilled('t1', amount: 600)];
    invoices.timeOf['p2'] = [unbilled('t3', userId: 2, amount: 250)];
    invoices.expensesOf['p1'] = const [notary];
    invoices.expensesOf['p2'] = const [];
    reports = FakeReports()
      ..confirmed = [
        confirmation('c1', status: 'fully_confirmed'),
        confirmation('c2', projectId: 'p2', status: 'fully_confirmed'),
      ];
    templates = MemoryTemplates();
    printer = FakePrinter();
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 1900),
    ThemeData? theme,
    String at = AppRoutes.timeTrackingCombinedInvoice,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: at,
      routes: [
        GoRoute(
          path: AppRoutes.timeTrackingCombinedInvoice,
          builder: (_, _) => Scaffold(
            body: TtCombinedInvoicePage(
              invoices: invoices,
              reports: reports,
              templates: templates,
              printer: printer,
              today: reportsToday,
              save: (_) async => true,
            ),
          ),
        ),
        GoRoute(
          path: '${AppRoutes.timeTrackingInvoices}/:id',
          builder: (_, state) => Scaffold(
            body: TtInvoiceDetailPage(
              invoiceId: state.pathParameters['id']!,
              invoices: invoices,
              printer: printer,
              save: (_) async => true,
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: theme ?? AppTheme.light, routerConfig: router),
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

  Future<void> chooseProjects(WidgetTester tester) async {
    await tap(tester, find.text('Выбрать проекты'));
    await tap(tester, find.text('Подписанные'));
    await tap(tester, find.text('Сделка Альфа'));
    await tap(tester, find.text('Абонентское сопровождение'));
    await tap(tester, find.text('Готово'));
  }

  Future<void> choosePayer(WidgetTester tester, String field, String name) =>
      tap(
        tester,
        find.text(field),
      ).then((_) => tap(tester, find.text(name).last));

  testWidgets('invoice is created from two projects', (tester) async {
    await pump(tester);
    await choosePayer(tester, 'Выберите клиента', 'Акме Групп');
    await chooseProjects(tester);
    expect(find.text('Проекты · 2'), findsOneWidget);
    await tap(tester, find.text('Загрузить часы'));
    expect(find.text('Состав счёта'), findsOneWidget);
    expect(find.textContaining('70.59%'), findsOneWidget);
    await tap(tester, find.text('Создать счёт'));
    expect(invoices.combined.single.amount, 900);
    expect(tester.takeException(), isNull);
  }, variant: platforms);

  testWidgets('sum is split between two companies', (tester) async {
    await pump(tester);
    await tap(tester, find.text('Разделить между компаниями'));
    expect(find.text('50%'), findsNWidgets(2));
    await choosePayer(tester, 'Компания 1', 'Акме Групп');
    expect(find.text('Выберите компанию в каждой строке'), findsOneWidget);
    await choosePayer(tester, 'Компания 2', 'Бета Инвест');
    await tap(tester, find.text('50%').first);
    await tester.enterText(find.byType(TextField).last, '70');
    await tap(tester, find.text('Готово'));
    expect(find.textContaining('должно быть 100%'), findsOneWidget);
    await tap(tester, find.text('Поровну').first);
    expect(find.text('50%'), findsNWidgets(2));
    await tap(tester, find.byTooltip('Убрать компанию'));
    expect(find.text('Разделить между компаниями'), findsOneWidget);
    expect(find.text('Акме Групп'), findsOneWidget);
  });

  testWidgets('unsigned projects are named', (tester) async {
    reports.confirmed = [];
    await pump(tester);
    await tap(tester, find.text('Выбрать проекты'));
    await tap(tester, find.text('Подписанные'));
    expect(find.text('Проекты не найдены'), findsOneWidget);
    await tap(tester, find.text('Все'));
    await tap(tester, find.text('Сделка Альфа'));
    await tap(tester, find.text('Готово'));
    await tap(tester, find.text('Загрузить часы'));
    expect(find.textContaining('• Сделка Альфа'), findsOneWidget);
    await tap(tester, find.text('Этот счёт — без всех подписей'));
    expect(find.textContaining('• Сделка Альфа'), findsNothing);
    expect(find.text('Загрузить часы'), findsOneWidget);
  });

  testWidgets('problems are shown before the invoice opens', (tester) async {
    invoices.attachFailures = 2;
    invoices.invoices = [sampleInvoice(id: 'c1')];
    await pump(tester);
    await choosePayer(tester, 'Выберите клиента', 'Акме Групп');
    await chooseProjects(tester);
    await tap(tester, find.text('Загрузить часы'));
    await tap(tester, find.text('Создать счёт'));
    expect(find.textContaining('не сохранился'), findsOneWidget);
    await tap(tester, find.text('Открыть счёт'));
    expect(find.byType(TtInvoiceDetailPage), findsOneWidget);
  });

  testWidgets('report preview is built from the form', (tester) async {
    printer.error = Exception('no');
    await pump(tester);
    await choosePayer(tester, 'Выберите клиента', 'Акме Групп');
    await chooseProjects(tester);
    expect(find.text('Предпросмотр отчёта'), findsNothing);
    await tap(tester, find.text('Загрузить часы'));
    await tester.enterText(find.byType(TextField).last, 'December fees');
    await tap(tester, find.text('Предпросмотр отчёта'));
    expect(find.byType(FileViewerPage), findsOneWidget);
    expect(printer.reports.single.feeTitle, 'December fees');
    expect(printer.reports.single.total, 900);
  });

  testWidgets('template is saved and applied', (tester) async {
    templates.items = const [
      CombinedTemplate(
        id: 'x',
        name: 'Холдинг',
        payerId: 'k2',
        projectIds: ['p1', 'p2'],
        feeTitle: 'Fees',
      ),
    ];
    await pump(tester);
    await tap(tester, find.text('Выберите шаблон'));
    await tap(tester, find.text('Холдинг'));
    expect(find.text('Бета Инвест'), findsOneWidget);
    expect(find.text('Fees'), findsOneWidget);
    await tap(tester, find.text('Сохранить как шаблон'));
    await tester.enterText(find.byType(TextField).last, 'Второй');
    await tap(tester, find.text('Сохранить'));
    expect([for (final t in templates.items) t.name], ['Холдинг', 'Второй']);
    await tap(tester, find.text('Второй'));
    await tap(tester, find.text('Удалить «Второй»'));
    expect(templates.items.single.name, 'Холдинг');
  });

  testWidgets('fits a narrow phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(320, 640), theme: AppTheme.dark);
    await tap(tester, find.text('Разделить между компаниями'));
    await choosePayer(tester, 'Компания 1', 'Акме Групп');
    await choosePayer(tester, 'Компания 2', 'Бета Инвест');
    await tester.scrollUntilVisible(
      find.text('Выбрать проекты'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await chooseProjects(tester);
    await tap(tester, find.text('Загрузить часы'));
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.textContaining('Создать 2'), findsOneWidget);
  }, variant: platforms);

  testWidgets('parts of the document are chosen before saving', (tester) async {
    printer.bankList = const [euroBank, rubBank];
    await pump(tester, at: AppRoutes.timeTrackingInvoicePath('i1'));
    await tap(tester, find.text('Состав и Word'));
    await tap(tester, find.text('Сопроводительное письмо'));
    await tap(tester, find.text('Имя инициатора отдельной колонкой'));
    await tap(tester, find.text('Русский'));
    await tap(tester, find.text(rubBank.label));
    await tap(tester, find.text('Word'));
    final (options, format) = printer.prints.single;
    expect(format, InvoiceFileFormat.word);
    expect(options!.parts, {InvoicePart.report, InvoicePart.invoice});
    expect(options.initiators, isTrue);
    expect(options.russian, isTrue);
    expect(options.bankId, rubBank.id);
    expect(tester.takeException(), isNull);
  }, variant: platforms);

  testWidgets('invoice card opens the print form', (tester) async {
    printer.error = Exception('no');
    await pump(tester, at: AppRoutes.timeTrackingInvoicePath('i1'));
    await tap(tester, find.text('Печатная форма'));
    expect(printer.invoices.single.id, 'i1');
    expect(find.byType(FileViewerPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: platforms);
}
