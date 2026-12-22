import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/app_sheet.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';
import 'package:kosta_legal/features/accounting/presentation/pages/accounting_page.dart';

import 'accounting_test_support.dart';

Widget _app(FakeAccountingRepository repo) {
  Widget target(String name) => Scaffold(body: Text('route:$name'));
  final router = GoRouter(
    initialLocation: AppRoutes.accounting,
    routes: [
      GoRoute(
        path: AppRoutes.accounting,
        builder: (_, _) => Scaffold(body: AccountingPage(repository: repo)),
        routes: [
          GoRoute(path: 'invoices', builder: (_, _) => target('invoices')),
          GoRoute(path: 'card', builder: (_, _) => target('card')),
          GoRoute(path: 'report', builder: (_, _) => target('report')),
        ],
      ),
      GoRoute(path: AppRoutes.expenses, builder: (_, _) => target('expenses')),
    ],
  );
  return MaterialApp.router(theme: AppTheme.light, routerConfig: router);
}

const _years = [
  RegistryYear(
    id: '2026',
    sheetName: 'Инвойс 2026',
    mode: RegistrySheetMode.active,
    rowCount: 120,
  ),
  RegistryYear(
    id: registrySystemYear,
    sheetName: '2026 (система)',
    mode: RegistrySheetMode.system,
    rowCount: 37,
  ),
];

void main() {
  testWidgets('shows every section and the system invoice count', (t) async {
    usePhoneView(t);
    await t.pumpWidget(_app(FakeAccountingRepository(years: _years)));
    await t.pumpAndSettle();

    expect(find.text('Документы и финансы'), findsOneWidget);
    for (final title in [
      'Инвойсы',
      'Расходы',
      'Отчётность',
      'Корпоративная карта',
      'Скоро в системе',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('37'), findsOneWidget);
    expect(find.text('120'), findsNothing);
  });

  testWidgets('hides the badge when the year list fails', (t) async {
    usePhoneView(t);
    await t.pumpWidget(
      _app(FakeAccountingRepository(yearsError: Exception('offline'))),
    );
    await t.pumpAndSettle();

    expect(find.byType(Badge), findsNothing);
    expect(find.text('Инвойсы'), findsOneWidget);
  });

  for (final (title, route) in [
    ('Инвойсы', 'invoices'),
    ('Отчётность', 'report'),
    ('Корпоративная карта', 'card'),
    ('Расходы', 'expenses'),
  ]) {
    testWidgets('$title opens its route', (t) async {
      usePhoneView(t);
      await t.pumpWidget(_app(FakeAccountingRepository()));
      await t.pumpAndSettle();

      await t.tap(find.text(title));
      await t.pumpAndSettle();
      expect(find.text('route:$route'), findsOneWidget);
    });
  }

  testWidgets('the upcoming tile explains itself in a dialog', (t) async {
    usePhoneView(t);
    await t.pumpWidget(_app(FakeAccountingRepository()));
    await t.pumpAndSettle();

    await t.tap(find.text('Скоро в системе'));
    await t.pumpAndSettle();
    expect(find.byType(AppSheetFrame), findsOneWidget);
    expect(find.text('Разделы в разработке'), findsNWidgets(2));

    await t.tap(find.text('Понятно'));
    await t.pumpAndSettle();
    expect(find.byType(AppSheetFrame), findsNothing);
  });

  testWidgets('tiles form two columns on wide screens', (t) async {
    t.view.physicalSize = const Size(1000, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_app(FakeAccountingRepository()));
    await t.pumpAndSettle();

    final invoices = t.getTopLeft(find.text('Инвойсы'));
    final expenses = t.getTopLeft(find.text('Расходы'));
    expect(expenses.dy, invoices.dy);
    expect(expenses.dx, greaterThan(invoices.dx));

    usePhoneView(t);
    await t.pumpAndSettle();
    final narrowInvoices = t.getTopLeft(find.text('Инвойсы'));
    final narrowExpenses = t.getTopLeft(find.text('Расходы'));
    expect(narrowExpenses.dx, narrowInvoices.dx);
    expect(narrowExpenses.dy, greaterThan(narrowInvoices.dy));
  });
}
