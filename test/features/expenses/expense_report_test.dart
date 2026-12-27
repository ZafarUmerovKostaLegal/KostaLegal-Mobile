import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_report.dart';

import 'expense_report_test_support.dart';

void main() {
  group('period', () {
    String label(ExpenseReportPeriod p, DateTime anchor) =>
        expenseRangeLabel(p.range(anchor));

    test('ranges', () {
      final day = DateTime(2026, 2, 14, 18);
      expect(label(ExpenseReportPeriod.month, day), '01.02.2026 — 28.02.2026');
      expect(label(ExpenseReportPeriod.ytd, day), '01.01.2026 — 14.02.2026');
      expect(label(ExpenseReportPeriod.last90, day), '16.11.2025 — 14.02.2026');
      expect(label(ExpenseReportPeriod.all, day), 'За всё время');
    });

    test('shifting never skips a short month', () {
      final march = DateTime(2026, 3, 31);
      expect(
        label(
          ExpenseReportPeriod.month,
          ExpenseReportPeriod.month.shift(march, -1),
        ),
        '01.02.2026 — 28.02.2026',
      );
      expect(
        label(
          ExpenseReportPeriod.ytd,
          ExpenseReportPeriod.ytd.shift(DateTime(2024, 2, 29), 1),
        ),
        '01.01.2025 — 28.02.2025',
      );
    });

    test('query carries scope and dates', () {
      final q = expenseReportQuery(
        ExpenseReportScope.partner,
        ExpenseReportRange(
          from: DateTime(2026, 1, 2),
          to: DateTime(2026, 3, 4),
        ),
      );
      expect(q.scopeMode, 'partner');
      expect(q.dateFrom, '2026-01-02');
      expect(q.dateTo, '2026-03-04');
      expect(
        expenseReportQuery(
          ExpenseReportScope.company,
          const ExpenseReportRange(),
        ).dateFrom,
        isNull,
      );
    });
  });

  test('filters combine groups with and, values with or', () {
    const f = ExpenseReportFilters(
      types: {'food', 'transport'},
      statuses: {ExpenseStatus.paid},
      payments: {'card'},
      reimbursable: true,
    );
    final ok = expense(
      '1',
      type: 'food',
      status: ExpenseStatus.paid,
      payment: 'card',
      reimbursable: true,
    );
    expect(f.matches(ok), isTrue);
    expect(f.matches(ok.copyWith(status: ExpenseStatus.draft)), isFalse);
    expect(
      const ExpenseReportFilters(
        payments: {'cash'},
      ).matches(expense('2', payment: null)),
      isFalse,
    );
    expect(f.activeCount, 4);
    expect(f.copyWith(reimbursable: () => null).activeCount, 3);
  });

  group('summary', () {
    final rows = [
      expense('1', amount: 100, usd: 1, date: DateTime(2026, 2, 3)),
      expense(
        '2',
        amount: 500,
        usd: 5,
        type: 'food',
        payment: null,
        reimbursable: true,
        date: DateTime(2026, 1, 3),
      ),
      expense(
        '3',
        amount: 200,
        status: ExpenseStatus.paid,
        subtype: 'partner_air',
      ),
    ];

    test('totals and ranked breakdowns', () {
      final s = ExpenseReportSummary.of(rows, ExpenseReportScope.company);
      expect(s.total.count, 3);
      expect(s.total.uzs, 800);
      expect(s.total.usd, 6);
      expect(s.reimbursablePercent, 33);
      expect(s.byType.map((e) => (e.label, e.uzs)), [
        ('Питание', 500.0),
        ('Транспорт', 300.0),
      ]);
      expect(s.byMonth.map((e) => e.label), ['2026-01', '2026-02']);
      expect(s.byStatus.first.label, 'Одобрено');
      expect(s.byPayment.first.label, 'Не указан');
    });

    test('partner scope groups by category', () {
      final s = ExpenseReportSummary.of(rows, ExpenseReportScope.partner);
      expect(s.byType.map((e) => e.label), ['Без категории', 'Авиабилеты']);
    });

    test('empty list has no division by zero', () {
      final s = ExpenseReportSummary.of(const [], ExpenseReportScope.company);
      expect(s.reimbursablePercent, 0);
      expect(s.byType, isEmpty);
    });
  });

  test('labels', () {
    expect(compactUzs(999), '999');
    expect(compactUzs(12600), '13 тыс');
    expect(compactUzs(2500000), '2,5 млн');
    expect(compactUzs(20000000), '20 млн');
    expect(compactUzs(1230000000), '1,23 млрд');
    expect(expenseMonthLabel('2026-03'), 'мар 2026');
    expect(expenseMonthLabel('??'), '??');
    expect(
      expenseAuthorLabel(expense('1', author: 'А', authorEmail: 'a@x')),
      'А (a@x)',
    );
    expect(
      expenseAuthorLabel(expense('1', author: 'a@x', authorEmail: 'a@x')),
      'a@x',
    );
    expect(expenseAuthorLabel(expense('1')), 'Пользователь #0');
    expect(
      expensePartnerLabel(expense('1', partnerUserId: 8)),
      'Пользователь #8',
    );
    expect(expensePartnerLabel(expense('1')), '');
  });

  group('columns', () {
    test('defaults differ by scope', () {
      final company = ExpenseReportColumn.defaults(ExpenseReportScope.company);
      final partner = ExpenseReportColumn.defaults(ExpenseReportScope.partner);
      expect(company, contains(ExpenseReportColumn.expenseType));
      expect(company, isNot(contains(ExpenseReportColumn.partnerUser)));
      expect(partner, contains(ExpenseReportColumn.partnerUser));
      expect(partner, isNot(contains(ExpenseReportColumn.expenseType)));
    });

    test('unknown saved names fall back to defaults', () {
      expect(
        ExpenseReportColumn.parse(['nope'], ExpenseReportScope.company),
        ExpenseReportColumn.defaults(ExpenseReportScope.company),
      );
      expect(
        ExpenseReportColumn.parse([
          'nope',
          'vendor',
        ], ExpenseReportScope.company),
        {ExpenseReportColumn.vendor},
      );
    });

    test('project and client come from the directory', () {
      const projects = {
        'p': ExpenseProjectLabel(project: 'Проект', client: 'Клиент'),
      };
      final known = expense('1', projectId: 'p');
      expect(ExpenseReportColumn.client.value(known, projects), 'Клиент');
      expect(ExpenseReportColumn.projectId.value(known, projects), 'Проект');
      expect(
        ExpenseReportColumn.projectId.value(
          expense('2', projectId: 'x'),
          projects,
        ),
        'x',
      );
      expect(ExpenseReportColumn.amountUzs.value(known, projects), 1000.0);
    });
  });
}
