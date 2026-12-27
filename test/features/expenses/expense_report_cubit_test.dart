import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/expenses/domain/corporate_card.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_report.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/corporate_card_cubit.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expense_report_cubit.dart';

import 'expense_report_test_support.dart';

void main() {
  late FakeExpenseReportRepository repo;

  setUp(() => repo = FakeExpenseReportRepository());

  group('corporate card', () {
    test('loads, filters locally and sums what is visible', () async {
      repo.rows = [
        expense('1', amount: 100, payment: 'card'),
        expense('2', amount: 50, author: 'Хасанов'),
      ];
      final cubit = CorporateCardCubit(repository: repo);
      await cubit.load();
      expect(repo.loads.single, corporateCardQueries);
      expect(cubit.state.totalUzs, 150);
      cubit.setFilters(const CorporateCardFilters(cardId: 'khasanov'));
      expect(cubit.state.visible.single.id, '2');
      expect(cubit.state.totalUzs, 50);
      expect(repo.loads, hasLength(1));
    });

    test('a failed refresh keeps the rows', () async {
      repo.rows = [expense('1')];
      final cubit = CorporateCardCubit(repository: repo);
      await cubit.load();
      repo.failure = const NetworkFailure('Нет сети');
      await cubit.load();
      expect(cubit.state.error, 'Нет сети');
      expect(cubit.state.rows, hasLength(1));
      repo.failure = null;
      await cubit.load();
      expect(cubit.state.error, isNull);
    });
  });

  group('report', () {
    ExpenseReportCubit cubit([
      ExpenseReportScope scope = ExpenseReportScope.company,
    ]) => ExpenseReportCubit(
      repository: repo,
      scope: scope,
      clock: () => DateTime(2026, 3, 31),
    );
    ExpensesListQuery last() => repo.loads.last.single;

    test('starts from the beginning of the year', () async {
      await cubit().load();
      expect(last().scopeMode, 'company');
      expect(last().dateFrom, '2026-01-01');
      expect(last().dateTo, '2026-03-31');
    });

    test('periods, shifting and own dates reload', () async {
      final c = cubit();
      await c.setPeriod(ExpenseReportPeriod.month);
      expect(last().dateFrom, '2026-03-01');
      await c.shift(-1);
      expect(last().dateFrom, '2026-02-01');
      expect(last().dateTo, '2026-02-28');
      await c.setDates(DateTime(2025, 5, 1), DateTime(2025, 6, 1));
      expect(last().dateFrom, '2025-05-01');
      expect(c.state.canShift, isFalse);
      await c.shift(1);
      expect(repo.loads, hasLength(3));
      await c.setPeriod(ExpenseReportPeriod.all);
      expect(last().dateFrom, isNull);
    });

    test('a late answer does not replace a newer one', () async {
      repo.gates.addAll([Completer(), Completer()]);
      repo.onLoad = (q) => [expense(q.single.scopeMode!)];
      final c = cubit();
      final first = c.load();
      final second = c.setScope(ExpenseReportScope.partner);
      repo.gates[1].complete();
      await second;
      repo.gates[0].complete();
      await first;
      expect(c.state.rows.single.id, 'partner');
      expect(c.state.loading, isFalse);
    });

    test('scope change resets types and takes its own columns', () async {
      final c = cubit();
      c.setFilters(
        const ExpenseReportFilters(types: {'food'}, payments: {'card'}),
      );
      await c.setScope(ExpenseReportScope.partner);
      expect(c.state.filters.types, isEmpty);
      expect(c.state.filters.payments, {'card'});
      expect(c.state.columns, contains(ExpenseReportColumn.partnerUser));
    });

    test('the last column cannot be removed', () async {
      repo.saved[ExpenseReportScope.company] = {ExpenseReportColumn.vendor};
      final c = cubit();
      await c.toggleColumn(ExpenseReportColumn.vendor);
      expect(c.state.columns, {ExpenseReportColumn.vendor});
      await c.toggleColumn(ExpenseReportColumn.id);
      expect(repo.saved[ExpenseReportScope.company], {
        ExpenseReportColumn.vendor,
        ExpenseReportColumn.id,
      });
      await c.resetColumns();
      expect(
        c.state.columns,
        ExpenseReportColumn.defaults(ExpenseReportScope.company),
      );
    });

    test('export sends only filtered rows with the chosen title', () async {
      repo.rows = [expense('1'), expense('2', status: ExpenseStatus.paid)];
      final c = cubit();
      await c.load();
      c.setFilters(const ExpenseReportFilters(statuses: {ExpenseStatus.paid}));
      final file = await c.export(ExpenseReportExport.full, title: ' ');
      expect(file?.name, 'full.xlsx');
      expect(repo.full.single.rows.single.id, '2');
      expect(repo.full.single.loaded, 2);
      expect(repo.full.single.title, 'Отчёт по расходам компании');
      await c.export(ExpenseReportExport.table, title: 'Мой');
      expect(repo.tables.single.title, 'Мой');
      expect(repo.tables.single.columns, c.state.columns);
    });

    test(
      'export failure is shown and nothing is exported when empty',
      () async {
        final c = cubit();
        await c.load();
        expect(await c.export(ExpenseReportExport.full, title: 'x'), isNull);
        expect(repo.full, isEmpty);
        repo
          ..rows = [expense('1')]
          ..exportFailure = const ServerFailure('Сбой');
        await c.load();
        expect(await c.export(ExpenseReportExport.full, title: 'x'), isNull);
        expect(c.state.exportError, 'Сбой');
        expect(c.state.exporting, isNull);
      },
    );
  });
}
