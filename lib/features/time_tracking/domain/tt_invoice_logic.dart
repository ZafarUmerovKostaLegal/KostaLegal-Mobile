import 'entities/tt_invoice.dart';
import 'entities/tt_partner_confirmation.dart';
import 'tt_report_period.dart';

const ttInvoiceCurrencies = ['USD', 'UZS', 'EUR', 'RUB', 'GBP'];

const ttInvoicePdfMaxBytes = 25 * 1024 * 1024;

const ttExtraFeeDefaultDescription = 'Фиксированная сумма';

Future<(A, B)> ttBoth<A, B>(Future<A> a, Future<B> b) async {
  await Future.wait<Object?>([a, b]);
  return (await a, await b);
}

double ttRoundMoney(double value) => (value * 100).round() / 100;

double? ttParseMoney(String raw) {
  final text = raw.replaceAll(RegExp(r'[\s\u00A0]'), '').replaceAll(',', '.');
  if (text.isEmpty) return null;
  final value = double.tryParse(text);
  return value == null || !value.isFinite ? null : ttRoundMoney(value);
}

String ttMoneyInput(double value) {
  if (value.abs() < 0.005) return '';
  final text = value.toStringAsFixed(2);
  return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
}

extension TtInvoiceRules on TtInvoice {
  bool get isPaid =>
      status == TtInvoiceStatus.paid || status == TtInvoiceStatus.clientPaid;

  bool get isCanceled => status == TtInvoiceStatus.canceled;

  bool get isDraft => status == TtInvoiceStatus.draft;

  bool get canSend => !isCanceled && !isPaid;

  bool get canUnsend =>
      status == TtInvoiceStatus.sent ||
      status == TtInvoiceStatus.viewed ||
      status == TtInvoiceStatus.overdue;

  bool get canMarkViewed =>
      status == TtInvoiceStatus.sent ||
      status == TtInvoiceStatus.partialPaid ||
      status == TtInvoiceStatus.overdue;

  bool get canPay => !isDraft && !isCanceled && !isPaid && balance > 0.005;

  bool get canCancel => !isCanceled && !isDraft;

  bool get canRestore => isCanceled;

  bool get canDelete => isDraft || isCanceled;

  bool get canEdit => isDraft;

  bool get createdBeforeSignatures => RegExp(
    'счёт сформирован до подписей|'
    'generated before all required partner signatures',
    caseSensitive: false,
  ).hasMatch(internalNote);

  TtInvoiceLine? get extraFeeLine {
    for (final line in lines) {
      if (line.kind == TtInvoiceLineKind.fixedFee) return line;
    }
    return null;
  }
}

class TtInvoiceLinesSummary {
  const TtInvoiceLinesSummary({
    required this.visible,
    this.ownAmount = false,
    this.closedTime = 0,
    this.closedExpenses = 0,
    this.worked = 0,
    this.workedCurrency = '',
  });

  final List<TtInvoiceLine> visible;
  final bool ownAmount;
  final int closedTime;
  final int closedExpenses;
  final double worked;
  final String workedCurrency;
}

TtInvoiceLinesSummary ttSummarizeLines(TtInvoice invoice) {
  final lines = invoice.lines;
  Iterable<TtInvoiceLine> of(TtInvoiceLineKind kind) =>
      lines.where((l) => l.kind == kind);
  final manual = of(TtInvoiceLineKind.manual).any((l) => !l.isZero);
  final time = of(TtInvoiceLineKind.time);
  final expenses = of(TtInvoiceLineKind.expense);
  final closedTime = time.where((l) => l.isZero).length;
  final closedExpenses = expenses.where((l) => l.isZero).length;
  final onlyExpenses = time.isEmpty && expenses.any((l) => !l.isZero);
  if (!manual || (closedTime + closedExpenses == 0 && !onlyExpenses)) {
    return TtInvoiceLinesSummary(visible: lines);
  }
  var worked = 0.0;
  final currencies = <String>{};
  for (final l in lines) {
    final amount = l.sourceAmount ?? 0;
    if (l.kind == TtInvoiceLineKind.manual || !l.isZero) continue;
    if (amount.abs() < 1e-9) continue;
    worked += amount;
    if (l.sourceCurrency.isNotEmpty) currencies.add(l.sourceCurrency);
  }
  return TtInvoiceLinesSummary(
    ownAmount: true,
    visible: [
      for (final l in lines)
        if (!l.isZero) l,
    ],
    closedTime: closedTime,
    closedExpenses: closedExpenses,
    worked: ttRoundMoney(worked),
    workedCurrency: currencies.length == 1
        ? currencies.single
        : invoice.currency,
  );
}

TtPartnerConfirmation? ttLatestConfirmed(
  Iterable<TtPartnerConfirmation> items,
  String projectId,
) {
  TtPartnerConfirmation? best;
  for (final item in items) {
    if (!item.isFullyConfirmed || item.projectId != projectId) continue;
    if (best == null || item.dateTo.compareTo(best.dateTo) > 0) best = item;
  }
  return best;
}

TtPartnerConfirmation? ttConfirmedFor(
  Iterable<TtPartnerConfirmation> items,
  String projectId,
  String from,
  String to,
) {
  for (final item in items) {
    if (item.isFullyConfirmed &&
        item.projectId == projectId &&
        item.dateFrom == from &&
        item.dateTo == to) {
      return item;
    }
  }
  return null;
}

String ttPreviousMonthEnd(String issueDate) {
  final date = ttParseIsoDate(issueDate);
  return date == null ? '' : ttIsoDate(DateTime(date.year, date.month, 0));
}

const _inMonth = [
  'январе',
  'феврале',
  'марте',
  'апреле',
  'мае',
  'июне',
  'июле',
  'августе',
  'сентябре',
  'октябре',
  'ноябре',
  'декабре',
];

String ttDefaultServiceDescription(String periodTo) {
  final date = ttParseIsoDate(periodTo);
  if (date == null) return 'Юридические услуги';
  return 'Юридические услуги, оказанные в '
      '${_inMonth[date.month - 1]} ${date.year} года';
}

double? ttExpensesIn(String currency, Iterable<TtUnbilledExpense> expenses) {
  if (expenses.isEmpty) return 0;
  return switch (currency) {
    'USD' => ttRoundMoney(expenses.fold(0, (sum, e) => sum + e.amountUsd)),
    'UZS' when expenses.every((e) => e.amountUzs > 0) => ttRoundMoney(
      expenses.fold(0, (sum, e) => sum + e.amountUzs),
    ),
    _ => null,
  };
}

int ttCalendarDays(String from, String to) {
  final a = ttParseIsoDate(from);
  final b = ttParseIsoDate(to);
  if (a == null || b == null) return 0;
  return DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
}

const _blockingStatuses = {
  'approved': 'одобрен',
  'pending_approval': 'на согласовании',
  'revision_required': 'на доработке',
  'draft': 'черновик',
};

bool ttExpenseBlocksInvoice({
  required String status,
  required String type,
  required bool reimbursable,
}) =>
    reimbursable &&
    type != 'partner_expense' &&
    _blockingStatuses.containsKey(status);

String ttExpenseStatusLabel(String status) =>
    _blockingStatuses[status] ?? status;

List<TtCurrencyStats> ttStatsFromRows(
  Iterable<({String currency, String partner, double amount})> rows,
) {
  final invoiced = <String, double>{};
  final partners = <String, Map<String, double>>{};
  for (final row in rows) {
    if (row.currency.isEmpty || row.amount <= 0) continue;
    invoiced[row.currency] = (invoiced[row.currency] ?? 0) + row.amount;
    if (row.partner.isEmpty) continue;
    final bucket = partners.putIfAbsent(row.currency, () => {});
    bucket[row.partner] = (bucket[row.partner] ?? 0) + row.amount;
  }
  return ttSortStats([
    for (final MapEntry(:key, :value) in invoiced.entries)
      TtCurrencyStats(
        currency: key,
        invoiced: value,
        partners: [
          for (final p in (partners[key] ?? const {}).entries)
            TtPartnerAmount(p.key, p.value),
        ],
      ),
  ]);
}

List<TtCurrencyStats> ttSortStats(List<TtCurrencyStats> stats) => [
  for (final s in stats)
    TtCurrencyStats(
      currency: s.currency,
      invoiced: s.invoiced,
      partners: [...s.partners]..sort((a, b) => b.amount.compareTo(a.amount)),
    ),
]..sort((a, b) => b.invoiced.compareTo(a.invoiced));
