import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_report.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/corporate_card_cubit.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expense_report_cubit.dart';
import 'package:kosta_legal/features/expenses/presentation/expense_ui.dart';
import 'package:kosta_legal/features/expenses/presentation/pages/corporate_card_page.dart';
import 'package:kosta_legal/features/expenses/presentation/pages/expense_report_page.dart';
import 'package:kosta_legal/features/expenses/presentation/widgets/expense_record_tile.dart';

import 'expense_report_test_support.dart';

final _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

void main() {
  late FakeExpenseReportRepository repo;
  late List<String> opened;
  late List<String> saved;

  setUp(() {
    repo = FakeExpenseReportRepository();
    opened = [];
    saved = [];
  });

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view
      ..physicalSize = const Size(390, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpCard(WidgetTester tester) => pump(
    tester,
    BlocProvider(
      create: (_) => CorporateCardCubit(repository: repo),
      child: CorporateCardPage(onOpen: opened.add),
    ),
  );

  Future<void> pumpReport(WidgetTester tester) => pump(
    tester,
    BlocProvider(
      create: (_) => ExpenseReportCubit(
        repository: repo,
        clock: () => DateTime(2026, 3, 9),
      ),
      child: ExpenseReportPage(
        onOpen: opened.add,
        save: (file) async {
          saved.add(file.name);
          return true;
        },
      ),
    ),
  );

  group('corporate card', () {
    testWidgets('shows operations, filters by card and opens one', (
      tester,
    ) async {
      repo.rows = [
        expense('1', amount: 1200, payment: 'card', description: 'Хостинг'),
        expense('2', amount: 300, author: 'Хасанов Н', description: 'Обед'),
      ];
      await pumpCard(tester);
      expect(
        find.textContaining(formatMoney(1500, currency: 'UZS')),
        findsOneWidget,
      );
      expect(find.text('Операций: 2'), findsOneWidget);
      final card = find.widgetWithText(ChoiceChip, 'Хасанов Н');
      await tester.dragUntilVisible(
        card,
        find.byKey(const Key('corporate-cards')),
        const Offset(-120, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Хостинг'), findsNothing);
      await tester.tap(find.text('Обед'));
      expect(opened, ['2']);
    }, variant: _platforms);

    testWidgets('filter sheet applies and the reset button clears', (
      tester,
    ) async {
      repo.rows = [expense('1', description: 'Такси')];
      await pumpCard(tester);
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Перечисление'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать'));
      await tester.pumpAndSettle();
      expect(find.text('По этой карте операций пока нет'), findsOneWidget);
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      expect(find.text('Такси'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('search and load failure with retry', (tester) async {
      repo.failure = const ServerFailure('Сервер недоступен');
      await pumpCard(tester);
      expect(find.text('Сервер недоступен'), findsOneWidget);
      repo
        ..failure = null
        ..rows = [
          expense('1', description: 'Такси'),
          expense('2', description: 'Кофе'),
        ];
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'коф');
      await tester.pumpAndSettle();
      expect(find.text('Такси'), findsNothing);
      expect(find.text('Кофе'), findsOneWidget);
    });
  });

  group('report', () {
    List<Expense> many(int n) => [
      for (var i = 0; i < n; i++)
        expense(
          '$i',
          amount: 1000000,
          usd: 80,
          description: 'Расход $i',
          date: DateTime(2026, 2, 1),
          author: 'Автор',
        ),
    ];

    testWidgets('shows totals, breakdowns and the list', (tester) async {
      repo.rows = [
        ...many(2),
        expense(
          'x',
          amount: 2000000,
          type: 'food',
          status: ExpenseStatus.paid,
          description: 'Ужин',
          date: DateTime(2026, 1, 5),
          reimbursable: true,
        ),
      ];
      await pumpReport(tester);
      expect(find.text('4 млн'), findsWidgets);
      expect(find.text('33%'), findsOneWidget);
      expect(find.text('из 3 загруженных'), findsOneWidget);
      expect(find.text('По типам расхода, UZS'), findsOneWidget);
      expect(find.text('янв 2026'), findsOneWidget);
      expect(find.text('Питание'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Ужин'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Ужин'));
      expect(opened, ['x']);
    }, variant: _platforms);

    testWidgets('long lists open in parts', (tester) async {
      repo.rows = many(35);
      await pumpReport(tester);
      final more = find.text('Показать ещё');
      await tester.scrollUntilVisible(
        more,
        600,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(more);
      await tester.pumpAndSettle();
      await tester.tap(more);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Расход 34'),
        600,
        scrollable: find.byType(Scrollable).first,
      );
      expect(more, findsNothing);
      expect(find.byType(ExpenseRecordTile), findsWidgets);
    });

    testWidgets('switches scope and period', (tester) async {
      await pumpReport(tester);
      expect(find.text('За этот период расходов нет'), findsOneWidget);
      await tester.tap(find.text('Партнёры'));
      await tester.pumpAndSettle();
      expect(repo.loads.last.single.scopeMode, 'partner');
      await tester.tap(find.text('Месяц'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Предыдущий период'));
      await tester.pumpAndSettle();
      expect(find.text('01.02.2026 — 28.02.2026'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('filters to nothing and back', (tester) async {
      repo.rows = many(1);
      await pumpReport(tester);
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Черновик'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать'));
      await tester.pumpAndSettle();
      expect(find.text('Ничего не найдено'), findsOneWidget);
      expect(find.byTooltip('Выгрузка в Excel'), findsNothing);
      await tester.tap(find.text('Сбросить фильтры'));
      await tester.pumpAndSettle();
      expect(find.text('Сводка за период'), findsOneWidget);
      expect(find.byTooltip('Выгрузка в Excel'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('exports a chosen set of columns', (tester) async {
      repo.rows = many(1);
      await pumpReport(tester);
      await tester.tap(find.byTooltip('Выгрузка в Excel'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Март');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Комментарий'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Таблица из'));
      await tester.pumpAndSettle();
      expect(saved, ['table.xlsx']);
      expect(repo.tables.single.title, 'Март');
      expect(repo.tables.single.columns, contains(ExpenseReportColumn.comment));
      expect(find.text('Файл сохранён'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('export failure stays in the sheet', (tester) async {
      repo
        ..rows = many(1)
        ..exportFailure = const ServerFailure('Сбой выгрузки');
      await pumpReport(tester);
      await tester.tap(find.byTooltip('Выгрузка в Excel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Полный отчёт со сводкой'));
      await tester.pumpAndSettle();
      expect(find.text('Сбой выгрузки'), findsOneWidget);
      expect(saved, isEmpty);
    });
  });
}
