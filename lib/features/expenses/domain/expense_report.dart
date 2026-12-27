import 'package:equatable/equatable.dart';

import 'entities/expense.dart';
import 'entities/expense_sections.dart';

enum ExpenseReportScope {
  company('Компания', 'Отчёт по расходам компании'),
  partner('Партнёры', 'Отчёт по расходам партнёров');

  const ExpenseReportScope(this.label, this.title);

  final String label;
  final String title;
}

enum ExpenseReportPeriod {
  month('Месяц'),
  last90('90 дней'),
  ytd('С начала года'),
  all('Всё время');

  const ExpenseReportPeriod(this.label);

  final String label;

  ExpenseReportRange range(DateTime anchor) {
    final day = DateTime(anchor.year, anchor.month, anchor.day);
    return switch (this) {
      all => const ExpenseReportRange(),
      last90 => ExpenseReportRange(
        from: DateTime(day.year, day.month, day.day - 90),
        to: day,
      ),
      ytd => ExpenseReportRange(from: DateTime(day.year), to: day),
      month => ExpenseReportRange(
        from: DateTime(day.year, day.month),
        to: DateTime(day.year, day.month + 1, 0),
      ),
    };
  }

  DateTime shift(DateTime anchor, int direction) => switch (this) {
    all => anchor,
    last90 => DateTime(anchor.year, anchor.month, anchor.day + direction * 90),
    ytd => _clampedDay(anchor.year + direction, anchor.month, anchor.day),
    month => DateTime(anchor.year, anchor.month + direction),
  };
}

DateTime _clampedDay(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > last ? last : day);
}

class ExpenseReportRange extends Equatable {
  const ExpenseReportRange({this.from, this.to});

  final DateTime? from;
  final DateTime? to;

  @override
  List<Object?> get props => [from, to];
}

String expenseIsoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

String expenseDotDate(DateTime? d) => d == null
    ? ''
    : '${d.day.toString().padLeft(2, '0')}.'
          '${d.month.toString().padLeft(2, '0')}.${d.year}';

String expenseRangeLabel(ExpenseReportRange range) {
  final ExpenseReportRange(:from, :to) = range;
  if (from == null && to == null) return 'За всё время';
  return '${from == null ? '…' : expenseDotDate(from)} — '
      '${to == null ? '…' : expenseDotDate(to)}';
}

ExpensesListQuery expenseReportQuery(
  ExpenseReportScope scope,
  ExpenseReportRange range,
) => ExpensesListQuery(
  scopeMode: scope.name,
  dateFrom: range.from == null ? null : expenseIsoDate(range.from!),
  dateTo: range.to == null ? null : expenseIsoDate(range.to!),
  sortBy: 'createdAt',
  sortOrder: 'desc',
);

const expenseReportStatuses = <ExpenseStatus>[
  ExpenseStatus.draft,
  ExpenseStatus.pendingApproval,
  ExpenseStatus.revisionRequired,
  ExpenseStatus.approved,
  ExpenseStatus.paid,
  ExpenseStatus.rejected,
  ExpenseStatus.withdrawn,
];

class ExpenseReportFilters extends Equatable {
  const ExpenseReportFilters({
    this.types = const {},
    this.statuses = const {},
    this.payments = const {},
    this.reimbursable,
  });

  final Set<String> types;
  final Set<ExpenseStatus> statuses;
  final Set<String> payments;
  final bool? reimbursable;

  int get activeCount => [
    types.isNotEmpty,
    statuses.isNotEmpty,
    payments.isNotEmpty,
    reimbursable != null,
  ].where((on) => on).length;

  bool matches(Expense e) =>
      (types.isEmpty || types.contains(e.expenseType)) &&
      (statuses.isEmpty || statuses.contains(e.status)) &&
      (payments.isEmpty || payments.contains(e.paymentMethod)) &&
      (reimbursable == null || e.isReimbursable == reimbursable);

  ExpenseReportFilters copyWith({
    Set<String>? types,
    Set<ExpenseStatus>? statuses,
    Set<String>? payments,
    bool? Function()? reimbursable,
  }) => ExpenseReportFilters(
    types: types ?? this.types,
    statuses: statuses ?? this.statuses,
    payments: payments ?? this.payments,
    reimbursable: reimbursable == null ? this.reimbursable : reimbursable(),
  );

  @override
  List<Object?> get props => [types, statuses, payments, reimbursable];
}

class ExpenseSlice extends Equatable {
  const ExpenseSlice({
    required this.label,
    this.count = 0,
    this.uzs = 0,
    this.usd = 0,
  });

  final String label;
  final int count;
  final double uzs;
  final double usd;

  ExpenseSlice _plus(Expense e) => ExpenseSlice(
    label: label,
    count: count + 1,
    uzs: uzs + e.amount,
    usd: usd + (e.equivalentAmount ?? 0),
  );

  @override
  List<Object?> get props => [label, count, uzs, usd];
}

List<ExpenseSlice> sliceExpenses(
  Iterable<Expense> rows,
  String Function(Expense) label,
) {
  final slices = <String, ExpenseSlice>{};
  for (final e in rows) {
    final key = label(e);
    slices[key] = (slices[key] ?? ExpenseSlice(label: key))._plus(e);
  }
  return slices.values.toList();
}

String expenseTypeName(Expense e) =>
    ExpenseCatalog.typeLabel(e.expenseType) ?? e.expenseType ?? 'Не указан';

String expenseSubtypeName(Expense e) =>
    ExpenseCatalog.categoryLabel(e.expenseSubtype) ?? 'Без категории';

String expenseReimbursableName(Expense e) =>
    e.isReimbursable ? 'Возмещаемый клиентом' : 'Невозмещаемый клиентом';

class ExpenseReportSummary extends Equatable {
  const ExpenseReportSummary({
    required this.total,
    required this.reimbursableCount,
    required this.byType,
    required this.byMonth,
    required this.byStatus,
    required this.byPayment,
  });

  factory ExpenseReportSummary.of(
    List<Expense> rows,
    ExpenseReportScope scope,
  ) {
    var total = const ExpenseSlice(label: 'Итого');
    for (final e in rows) {
      total = total._plus(e);
    }
    List<ExpenseSlice> ranked(String Function(Expense) label) =>
        sliceExpenses(rows, label)..sort((a, b) => b.uzs.compareTo(a.uzs));
    return ExpenseReportSummary(
      total: total,
      reimbursableCount: rows.where((e) => e.isReimbursable).length,
      byType: ranked(
        scope == ExpenseReportScope.partner
            ? expenseSubtypeName
            : expenseTypeName,
      ),
      byMonth: sliceExpenses(
        rows.where((e) => e.date != null),
        (e) => expenseIsoDate(e.date!).substring(0, 7),
      )..sort((a, b) => a.label.compareTo(b.label)),
      byStatus: ranked((e) => e.statusLabel),
      byPayment: ranked(
        (e) =>
            ExpenseCatalog.paymentLabel(e.paymentMethod) ??
            e.paymentMethod ??
            'Не указан',
      ),
    );
  }

  final ExpenseSlice total;
  final int reimbursableCount;
  final List<ExpenseSlice> byType;
  final List<ExpenseSlice> byMonth;
  final List<ExpenseSlice> byStatus;
  final List<ExpenseSlice> byPayment;

  int get reimbursablePercent =>
      total.count == 0 ? 0 : (100 * reimbursableCount / total.count).round();

  @override
  List<Object?> get props => [
    total,
    reimbursableCount,
    byType,
    byMonth,
    byStatus,
    byPayment,
  ];
}

const _months = [
  'янв',
  'фев',
  'мар',
  'апр',
  'май',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];

String expenseMonthLabel(String yearMonth) {
  final parts = yearMonth.split('-');
  final month = parts.length == 2 ? int.tryParse(parts[1]) : null;
  if (month == null || month < 1 || month > 12) return yearMonth;
  return '${_months[month - 1]} ${parts[0]}';
}

String compactUzs(double value) {
  String trimmed(double v) => v
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '')
      .replaceFirst('.', ',');
  final abs = value.abs();
  if (abs >= 1e9) return '${trimmed(value / 1e9)} млрд';
  if (abs >= 1e6) return '${trimmed(value / 1e6)} млн';
  if (abs >= 1e3) return '${(value / 1e3).round()} тыс';
  return value.round().toString();
}

class ExpenseProjectLabel extends Equatable {
  const ExpenseProjectLabel({required this.project, required this.client});

  final String project;
  final String client;

  @override
  List<Object?> get props => [project, client];
}

typedef ExpenseProjectLabels = Map<String, ExpenseProjectLabel>;

String expenseClientName(Expense e, ExpenseProjectLabels projects) =>
    projects[e.projectId]?.client ?? '';

String expenseProjectName(Expense e, ExpenseProjectLabels projects) {
  final id = (e.projectId ?? '').trim();
  if (id.isEmpty) return e.projectName ?? '';
  final name = projects[id]?.project ?? '';
  return name.isNotEmpty ? name : e.projectName ?? id;
}

String expenseAuthorLabel(Expense e) {
  final name = (e.authorName ?? '').trim();
  final email = (e.authorEmail ?? '').trim();
  if (name.isNotEmpty && email.isNotEmpty && name != email) {
    return '$name ($email)';
  }
  if (name.isNotEmpty) return name;
  return email.isNotEmpty ? email : 'Пользователь #${e.createdByUserId}';
}

String expensePartnerLabel(Expense e) {
  final name = (e.partnerName ?? e.partnerEmail ?? '').trim();
  if (name.isNotEmpty) return name;
  final id = e.partnerUserId ?? 0;
  return id > 0 ? 'Пользователь #$id' : '';
}

enum ExpenseReportColumn {
  id('ID заявки', width: 43),
  expenseDate('Дата расхода', width: 17, company: true, partner: true),
  description('Описание', width: 31, company: true, partner: true),
  expenseType('Тип', width: 20, company: true),
  expenseSubtype('Категория партнёра', width: 25, partner: true),
  partnerUser('Партнёр', width: 28, partner: true),
  status('Статус', width: 20, company: true, partner: true),
  amountUzs('Сумма, UZS', width: 18, company: true, partner: true),
  equivalentUsd('Эквивалент, USD', width: 18, company: true, partner: true),
  isReimbursable('Возмещение', width: 18, company: true, partner: true),
  paymentMethod('Способ оплаты', width: 22),
  client('Клиент', width: 28, company: true, partner: true),
  vendor('Контрагент / поставщик', width: 25, company: true, partner: true),
  projectId('Проект', width: 28, company: true, partner: true),
  comment('Комментарий', width: 28),
  businessPurpose('Цель', width: 25),
  author('Автор', width: 28, company: true, partner: true),
  createdAt('Создано', width: 17);

  const ExpenseReportColumn(
    this.label, {
    required this.width,
    this.company = false,
    this.partner = false,
  });

  final String label;
  final double width;
  final bool company;
  final bool partner;

  static Set<ExpenseReportColumn> defaults(ExpenseReportScope scope) => {
    for (final c in values)
      if (scope == ExpenseReportScope.partner ? c.partner : c.company) c,
  };

  static Set<ExpenseReportColumn> parse(
    Iterable<String>? names,
    ExpenseReportScope scope,
  ) {
    final known = {
      for (final c in values)
        if (names?.contains(c.name) ?? false) c,
    };
    return known.isEmpty ? defaults(scope) : known;
  }

  Object value(Expense e, ExpenseProjectLabels projects) => switch (this) {
    id => e.id,
    expenseDate => expenseDotDate(e.date),
    description => e.description,
    expenseType => expenseTypeName(e),
    expenseSubtype => ExpenseCatalog.categoryLabel(e.expenseSubtype) ?? '',
    partnerUser => expensePartnerLabel(e),
    status => e.statusLabel,
    amountUzs => e.amount,
    equivalentUsd => e.equivalentAmount ?? 0.0,
    isReimbursable => expenseReimbursableName(e),
    paymentMethod =>
      ExpenseCatalog.paymentLabel(e.paymentMethod) ?? e.paymentMethod ?? '',
    client => expenseClientName(e, projects),
    vendor => e.vendor ?? '',
    projectId => expenseProjectName(e, projects),
    comment => e.comment ?? '',
    businessPurpose => e.businessPurpose ?? '',
    author => expenseAuthorLabel(e),
    createdAt => expenseDotDate(e.createdAt),
  };
}

class ExpenseReportDocument extends Equatable {
  const ExpenseReportDocument({
    required this.title,
    required this.range,
    required this.rows,
    this.loaded = 0,
    this.columns = const {},
  });

  final String title;
  final ExpenseReportRange range;
  final List<Expense> rows;
  final int loaded;
  final Set<ExpenseReportColumn> columns;

  @override
  List<Object?> get props => [title, range, rows, loaded, columns];
}
