import 'package:equatable/equatable.dart';

import 'entities/expense.dart';
import 'entities/expense_sections.dart';

class CorporateCard extends Equatable {
  const CorporateCard({
    required this.id,
    required this.owner,
    this.kind = '',
    this.aliases = const [],
  });

  final String id;
  final String owner;
  final String kind;
  final List<String> aliases;

  @override
  List<Object?> get props => [id, owner, kind, aliases];
}

const generalCardId = 'general';
const officeCardId = 'office';

const corporateCardGeneralKind = 'общий';
const corporateCardPartnerKind = 'расход партнера';

const corporateCards = <CorporateCard>[
  CorporateCard(
    id: 'akhmadjonov',
    owner: 'Ахмаджонов А',
    kind: corporateCardPartnerKind,
    aliases: ['ахмадж', 'akhmad', 'ahmadjon', 'aakhmad'],
  ),
  CorporateCard(
    id: 'khasanov',
    owner: 'Хасанов Н',
    kind: corporateCardGeneralKind,
    aliases: ['хасанов', 'khasanov', 'hasanov', 'xasanov'],
  ),
  CorporateCard(
    id: 'grigoryan',
    owner: 'Григорян В',
    kind: 'офисный расход',
    aliases: ['григор', 'grigor', 'grigoryan'],
  ),
  CorporateCard(
    id: 'dogonkin',
    owner: 'Догонкин М',
    aliases: ['догонк', 'dogonkin', 'dogonk'],
  ),
  CorporateCard(
    id: 'yunusov',
    owner: 'Юнусов Ш',
    aliases: ['юнусов', 'yunusov', 'iunusov', 'yunus'],
  ),
  CorporateCard(
    id: generalCardId,
    owner: 'Общий',
    kind: corporateCardGeneralKind,
  ),
  CorporateCard(id: officeCardId, owner: 'Карта офиса'),
];

final corporateCardKinds = <String>{
  for (final card in corporateCards)
    if (card.kind.isNotEmpty) card.kind,
}.toList();

const corporateCardQueries = <ExpensesListQuery>[
  ExpensesListQuery(
    paymentMethod: 'card',
    sortBy: 'createdAt',
    sortOrder: 'desc',
  ),
  ExpensesListQuery(
    expenseType: 'partner_expense',
    sortBy: 'createdAt',
    sortOrder: 'desc',
  ),
  ExpensesListQuery(
    expenseType: 'company_expense',
    sortBy: 'createdAt',
    sortOrder: 'desc',
  ),
];

String expensePersonName(Expense e) =>
    (e.partnerName ?? e.authorName ?? e.partnerEmail ?? e.authorEmail ?? '')
        .trim();

CorporateCard? corporateCardOf(Expense e) {
  final hay = [
    e.partnerName,
    e.partnerEmail,
    e.authorName,
    e.authorEmail,
  ].whereType<String>().join(' ').toLowerCase();
  for (final card in corporateCards) {
    if (card.aliases.any(hay.contains)) return card;
  }
  return null;
}

bool isGeneralExpense(Expense e) =>
    e.expenseType == 'company_expense' ||
    (e.expenseSubtype ?? '').trim() == 'partner_general';

bool _isPartner(Expense e) => e.expenseType == 'partner_expense';

bool _isOfficeCard(Expense e) =>
    (e.paymentMethod ?? '').toLowerCase() == 'card';

String corporateCardOwner(Expense e) {
  if (isGeneralExpense(e)) return 'Общий';
  final card = corporateCardOf(e);
  if (card != null) return card.owner;
  final person = expensePersonName(e);
  if (_isPartner(e)) return person.isEmpty ? 'Расход партнера' : person;
  if (_isOfficeCard(e)) return 'Карта офиса';
  return person.isEmpty ? '—' : person;
}

String corporateCardKind(Expense e) {
  if (isGeneralExpense(e)) return corporateCardGeneralKind;
  if (_isPartner(e)) return corporateCardPartnerKind;
  return corporateCardOf(e)?.kind ?? '';
}

String corporateCardDescription(Expense e) {
  final description = e.description.trim();
  if (description.isNotEmpty) return description;
  final purpose = (e.businessPurpose ?? '').trim();
  if (purpose.isNotEmpty) return purpose;
  return _isOfficeCard(e) && !_isPartner(e)
      ? 'обязательное по карте офиса'
      : '—';
}

bool belongsToCorporateCard(Expense e, String? cardId) => switch (cardId) {
  null => true,
  generalCardId => isGeneralExpense(e),
  officeCardId =>
    _isOfficeCard(e) &&
        !_isPartner(e) &&
        !isGeneralExpense(e) &&
        corporateCardOf(e) == null,
  _ => corporateCardOf(e)?.id == cardId,
};

enum CorporateCardSort {
  dateDesc('Сначала новые'),
  dateAsc('Сначала старые'),
  amountDesc('Сумма по убыванию'),
  amountAsc('Сумма по возрастанию');

  const CorporateCardSort(this.label);

  final String label;
}

class CorporateCardFilters extends Equatable {
  const CorporateCardFilters({
    this.cardId,
    this.kind,
    this.payment,
    this.from,
    this.to,
    this.search = '',
    this.sort = CorporateCardSort.dateDesc,
  });

  final String? cardId;
  final String? kind;
  final String? payment;
  final DateTime? from;
  final DateTime? to;
  final String search;
  final CorporateCardSort sort;

  int get activeCount => [
    kind != null,
    payment != null,
    from != null || to != null,
    sort != CorporateCardSort.dateDesc,
  ].where((on) => on).length;

  bool get isDefault => this == const CorporateCardFilters();

  CorporateCardFilters copyWith({
    String? Function()? cardId,
    String? Function()? kind,
    String? Function()? payment,
    (DateTime?, DateTime?)? dates,
    String? search,
    CorporateCardSort? sort,
  }) => CorporateCardFilters(
    cardId: cardId == null ? this.cardId : cardId(),
    kind: kind == null ? this.kind : kind(),
    payment: payment == null ? this.payment : payment(),
    from: dates == null ? from : dates.$1,
    to: dates == null ? to : dates.$2,
    search: search ?? this.search,
    sort: sort ?? this.sort,
  );

  @override
  List<Object?> get props => [cardId, kind, payment, from, to, search, sort];
}

List<Expense> filterCorporateCard(
  List<Expense> rows,
  CorporateCardFilters filters,
) {
  final query = filters.search.trim().toLowerCase();
  final list = [
    for (final e in rows)
      if (belongsToCorporateCard(e, filters.cardId) &&
          (filters.kind == null || corporateCardKind(e) == filters.kind) &&
          (filters.payment == null || e.paymentMethod == filters.payment) &&
          expenseInDates(e, filters.from, filters.to) &&
          (query.isEmpty || _searchText(e).contains(query)))
        e,
  ];
  int byDate(Expense a, Expense b) =>
      (a.date ?? DateTime(0)).compareTo(b.date ?? DateTime(0));
  return list..sort(
    (a, b) => switch (filters.sort) {
      CorporateCardSort.dateDesc => byDate(b, a),
      CorporateCardSort.dateAsc => byDate(a, b),
      CorporateCardSort.amountDesc => b.amount.compareTo(a.amount),
      CorporateCardSort.amountAsc => a.amount.compareTo(b.amount),
    },
  );
}

String _searchText(Expense e) => [
  corporateCardOwner(e),
  corporateCardKind(e),
  corporateCardDescription(e),
  expensePersonName(e),
  e.vendor,
  e.comment,
].whereType<String>().join(' ').toLowerCase();

bool expenseInDates(Expense e, DateTime? from, DateTime? to) {
  if (from == null && to == null) return true;
  final date = e.date;
  if (date == null) return from == null;
  final day = DateTime(date.year, date.month, date.day);
  return (from == null || !day.isBefore(from)) &&
      (to == null || !day.isAfter(to));
}

double expensesTotalUzs(Iterable<Expense> rows) =>
    rows.fold(0, (sum, e) => sum + e.amount);

String corporateCardPaymentLabel(String? method) => switch (method) {
  'cash' => 'Наличные',
  'transfer' => 'Перечисление',
  'card' => 'Карта офиса',
  _ => ExpenseCatalog.paymentLabel(method) ?? method ?? '—',
};
