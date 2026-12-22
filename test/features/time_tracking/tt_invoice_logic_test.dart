import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_invoice_logic.dart';

import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

void main() {
  test('statuses are parsed with a safe fallback', () {
    expect(TtInvoiceStatus.parse(' PAID '), TtInvoiceStatus.paid);
    expect(TtInvoiceStatus.parse('cancelled'), TtInvoiceStatus.canceled);
    expect(TtInvoiceStatus.parse('???'), TtInvoiceStatus.draft);
  });

  test('money input accepts spaces and commas', () {
    expect(ttParseMoney('1 250,50'), 1250.5);
    expect(ttParseMoney('1\u00A0000'), 1000);
    expect(ttParseMoney('12.345'), 12.35);
    expect(ttParseMoney(''), isNull);
    expect(ttParseMoney('abc'), isNull);
    expect(ttMoneyInput(0), '');
    expect(ttMoneyInput(1200), '1200');
    expect(ttMoneyInput(12.5), '12.50');
  });

  test('each status allows only its own actions', () {
    final draft = sampleInvoice();
    expect(draft.canEdit && draft.canDelete && draft.canSend, isTrue);
    expect(draft.canPay || draft.canCancel || draft.canUnsend, isFalse);

    final sent = sampleInvoice(status: TtInvoiceStatus.sent);
    expect(
      sent.canPay && sent.canCancel && sent.canUnsend && sent.canMarkViewed,
      isTrue,
    );
    expect(sent.canEdit || sent.canDelete || sent.canRestore, isFalse);

    final paid = sampleInvoice(status: TtInvoiceStatus.paid, paid: 4850);
    expect(paid.canCancel, isTrue);
    expect(paid.canPay || paid.canSend || paid.canUnsend, isFalse);

    final canceled = sampleInvoice(status: TtInvoiceStatus.canceled);
    expect(canceled.canRestore && canceled.canDelete, isTrue);
    expect(canceled.canPay || canceled.canSend || canceled.canCancel, isFalse);
  });

  test('warning about missing signatures comes from the internal note', () {
    expect(sampleInvoice().createdBeforeSignatures, isFalse);
    expect(
      sampleInvoice(
        internalNote: 'Внимание: счёт сформирован до подписей партнёров',
      ).createdBeforeSignatures,
      isTrue,
    );
  });

  test('own amount hides the closed lines and sums the worked amount', () {
    final summary = ttSummarizeLines(
      sampleInvoice(
        lines: const [
          TtInvoiceLine(id: 'm', kind: TtInvoiceLineKind.manual, total: 900),
          TtInvoiceLine(
            id: 't',
            kind: TtInvoiceLineKind.time,
            sourceAmount: 700,
            sourceCurrency: 'EUR',
          ),
          TtInvoiceLine(
            id: 'e',
            kind: TtInvoiceLineKind.expense,
            sourceAmount: 50,
            sourceCurrency: 'EUR',
          ),
        ],
      ),
    );
    expect(summary.ownAmount, isTrue);
    expect(summary.visible.map((l) => l.id), ['m']);
    expect((summary.closedTime, summary.closedExpenses), (1, 1));
    expect((summary.worked, summary.workedCurrency), (750, 'EUR'));

    final regular = ttSummarizeLines(sampleInvoice());
    expect(regular.ownAmount, isFalse);
    expect(regular.visible, hasLength(2));
  });

  test('signed report is found by project and exact period', () {
    final items = [
      confirmation('a', status: 'fully_confirmed', to: '2026-11-30'),
      confirmation('b', status: 'fully_confirmed', to: '2026-12-31'),
      confirmation('c', to: '2027-01-31'),
      confirmation(
        'd',
        projectId: 'p2',
        status: 'fully_confirmed',
        to: '2027-02-28',
      ),
    ];
    expect(ttLatestConfirmed(items, 'p1')?.id, 'b');
    expect(ttLatestConfirmed(items, 'p9'), isNull);
    expect(ttConfirmedFor(items, 'p1', '2026-12-01', '2026-11-30')?.id, 'a');
    expect(ttConfirmedFor(items, 'p1', '2026-12-01', '2027-01-31'), isNull);
  });

  test('dates and default texts', () {
    expect(ttPreviousMonthEnd('2026-03-15'), '2026-02-28');
    expect(ttPreviousMonthEnd('2026-01-15'), '2025-12-31');
    expect(ttCalendarDays('2026-12-18', '2027-01-17'), 30);
    expect(
      ttDefaultServiceDescription('2026-12-31'),
      'Юридические услуги, оказанные в декабре 2026 года',
    );
  });

  test('expenses are converted locally only when amounts are known', () {
    expect(ttExpensesIn('USD', unbilledExpenseSample), 50);
    expect(ttExpensesIn('UZS', unbilledExpenseSample), 600000);
    expect(ttExpensesIn('EUR', unbilledExpenseSample), isNull);
    expect(ttExpensesIn('EUR', const []), 0);
  });

  test('only unpaid reimbursable expenses block an invoice', () {
    bool blocks(String status, {String type = '', bool own = true}) =>
        ttExpenseBlocksInvoice(status: status, type: type, reimbursable: own);
    expect(blocks('approved'), isTrue);
    expect(blocks('paid'), isFalse);
    expect(blocks('approved', own: false), isFalse);
    expect(blocks('approved', type: 'partner_expense'), isFalse);
  });

  test('statistics group rows by currency and partner', () {
    final stats = ttStatsFromRows([
      (currency: 'EUR', partner: 'VGB', amount: 100),
      (currency: 'USD', partner: 'AAA', amount: 200),
      (currency: 'USD', partner: 'VGB', amount: 500),
      (currency: 'USD', partner: '', amount: 50),
      (currency: '', partner: 'AAA', amount: 900),
      (currency: 'USD', partner: 'AAA', amount: 0),
    ]);
    expect(stats.map((s) => (s.currency, s.invoiced)), [
      ('USD', 750),
      ('EUR', 100),
    ]);
    expect(stats.first.partners.map((p) => p.partner), ['VGB', 'AAA']);
    expect(stats.first.partnersTotal, 700);
  });

  test('billing directory keeps open projects and their clients', () {
    const directory = TtInvoiceDirectory(
      clients: [
        TtInvoiceClient(id: 'a', name: 'А'),
        TtInvoiceClient(id: 'b', name: 'Б'),
        TtInvoiceClient(id: 'c', name: 'В', archived: true),
      ],
      projects: [
        TtInvoiceProject(id: '1', clientId: 'a', name: '1'),
        TtInvoiceProject(id: '2', clientId: 'b', name: '2', closed: true),
        TtInvoiceProject(id: '3', clientId: 'c', name: '3'),
      ],
    );
    expect(directory.billable.clients.map((c) => c.id), ['a']);
    expect(directory.projectsOf('b').single.id, '2');
  });
}
