import 'package:equatable/equatable.dart';

import 'expense.dart';

enum ExpenseSection {
  company('Компания', 'Расходы компании'),
  corporateCard('Корп. карта', 'Корпоративная карта'),
  partners('Партнёры', 'Расходы партнёров'),
  clients('За клиентов', 'Расходы за клиентов'),
  approvals('Согласование', 'Заявки на согласование'),
  cash('Касса', 'Касса');

  const ExpenseSection(this.label, this.title);

  final String label;

  final String title;

  bool get isList => this != cash;

  bool get hasStatusFilter => this != approvals && this != cash;
}

abstract final class ExpenseAccess {
  static String _key(String? s) => (s ?? '')
      .trim()
      .toLowerCase()
      .replaceAll('ё', 'е')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  static bool _mentionsPartner(String key) =>
      key.contains('партнер') || key.contains('partner');

  static bool isMainAdmin(String? role) =>
      _key(role) == 'главный администратор';

  static bool isPartner(String? role, String? position) {
    if (_mentionsPartner(_key(role))) return true;
    final p = _key(position);
    return _mentionsPartner(p) || p == 'it specialist';
  }

  static bool canSeeCash(String? role, String? position) =>
      isMainAdmin(role) || isPartner(role, position);

  static bool canModerate(String? role, String? position) {
    final k = _key(role);
    if (k.isEmpty) return false;
    return k == 'главный администратор' ||
        k == 'администратор' ||
        k == 'партнер' ||
        canSeeCash(role, position);
  }

  static List<ExpenseSection> visibleSections(String? role, String? position) {
    return [
      ExpenseSection.company,
      ExpenseSection.corporateCard,
      ExpenseSection.partners,
      ExpenseSection.clients,
      if (canModerate(role, position)) ExpenseSection.approvals,
      if (canSeeCash(role, position)) ExpenseSection.cash,
    ];
  }
}

abstract final class ExpenseCatalog {
  static const types = <String, String>{
    'transport': 'Транспорт',
    'food': 'Питание',
    'accommodation': 'Проживание',
    'purchase': 'Закупка',
    'services': 'Сервисы',
    'entertainment': 'Представительские',
    'client_expense': 'За клиента',
    'partner_expense': 'Расход партнёра',
    'company_expense': 'Расход компании',
    'other': 'Прочее',
  };

  static const partnerCategories = <String, String>{
    'partner_fuel': 'Заправка',
    'partner_air': 'Авиабилеты',
    'partner_meetings_food': 'Встречи, рестораны',
    'partner_shop': 'Покупки',
    'partner_misc': 'Разное',
    'partner_general': 'Общий расход',
  };

  static const _legacyPartnerCategories = <String, String>{
    'partner_office': 'Офис и административные',
    'partner_travel': 'Командировки и проезд',
    'partner_representation': 'Представительские',
    'partner_marketing': 'Маркетинг и PR',
    'partner_professional': 'Профессиональные услуги',
    'partner_equipment': 'IT и оборудование',
    'partner_other': 'Прочее',
  };

  static const payments = <String, String>{
    'cash': 'Наличные / личная карта',
    'transfer': 'Перечисление',
    'card': 'Корпоративная карта',
  };

  static String? typeLabel(String? type) => types[(type ?? '').trim()];

  static String? categoryLabel(String? subtype) {
    final s = (subtype ?? '').trim();
    if (s.isEmpty) return null;
    return partnerCategories[s] ?? _legacyPartnerCategories[s] ?? s;
  }

  static String? paymentLabel(String? method) =>
      payments[(method ?? '').trim().toLowerCase()];

  static Map<String, String> typesFor(ExpenseSection section) {
    switch (section) {
      case ExpenseSection.company:
      case ExpenseSection.approvals:
        return {
          for (final e in types.entries)
            if (e.key != 'partner_expense') e.key: e.value,
        };
      case ExpenseSection.corporateCard:
        return {
          for (final e in types.entries)
            if (e.key != 'partner_expense' && e.key != 'client_expense')
              e.key: e.value,
        };
      case ExpenseSection.partners:
      case ExpenseSection.clients:
      case ExpenseSection.cash:
        return const {};
    }
  }
}

enum ExpensePeriod {
  all('Весь период'),
  today('Сегодня'),
  week('Эта неделя'),
  month('Этот месяц'),
  prevMonth('Прошлый месяц'),
  quarter('Этот квартал'),
  ytd('С начала года'),
  last90('90 дней');

  const ExpensePeriod(this.label);
  final String label;

  (DateTime, DateTime)? range(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (this) {
      case ExpensePeriod.all:
        return null;
      case ExpensePeriod.today:
        return (today, today);
      case ExpensePeriod.week:
        return (today.subtract(Duration(days: today.weekday - 1)), today);
      case ExpensePeriod.month:
        return (DateTime(today.year, today.month), today);
      case ExpensePeriod.prevMonth:
        return (
          DateTime(today.year, today.month - 1),
          DateTime(today.year, today.month, 0),
        );
      case ExpensePeriod.quarter:
        final first = ((today.month - 1) ~/ 3) * 3 + 1;
        return (DateTime(today.year, first), today);
      case ExpensePeriod.ytd:
        return (DateTime(today.year), today);
      case ExpensePeriod.last90:
        return (today.subtract(const Duration(days: 89)), today);
    }
  }
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

class ExpenseFilters extends Equatable {
  const ExpenseFilters({
    this.search = '',
    this.period = ExpensePeriod.all,
    this.type,
    this.category,
    this.reimbursable,
  });

  final String search;
  final ExpensePeriod period;

  final String? type;

  final String? category;
  final bool? reimbursable;

  int get activeCount =>
      (period == ExpensePeriod.all ? 0 : 1) +
      (type == null ? 0 : 1) +
      (category == null ? 0 : 1) +
      (reimbursable == null ? 0 : 1);

  ExpenseFilters copyWith({
    String? search,
    ExpensePeriod? period,
    String? type,
    bool clearType = false,
    String? category,
    bool clearCategory = false,
    bool? reimbursable,
    bool clearReimbursable = false,
  }) {
    return ExpenseFilters(
      search: search ?? this.search,
      period: period ?? this.period,
      type: clearType ? null : (type ?? this.type),
      category: clearCategory ? null : (category ?? this.category),
      reimbursable: clearReimbursable
          ? null
          : (reimbursable ?? this.reimbursable),
    );
  }

  ExpenseFilters forSection(ExpenseSection section) {
    final types = ExpenseCatalog.typesFor(section);
    return ExpenseFilters(
      search: search,
      period: period,
      type: type != null && types.containsKey(type) ? type : null,
      category: section == ExpenseSection.partners ? category : null,
      reimbursable: reimbursable,
    );
  }

  ExpensesListQuery query(
    ExpenseSection section, {
    String? status,
    DateTime? now,
    int limit = 100,
  }) {
    final range = period.range(now ?? DateTime.now());
    final q = search.trim();
    String? scope;
    String? expenseType;
    String? exclude;
    String? payment;
    switch (section) {
      case ExpenseSection.company:
        scope = 'company';
        expenseType = type;
      case ExpenseSection.corporateCard:
        scope = 'company';
        payment = 'card';
        expenseType = type;
        if (type == null) exclude = 'client_expense';
      case ExpenseSection.partners:
        scope = 'partner';
        expenseType = 'partner_expense';
      case ExpenseSection.clients:
        scope = 'company';
        expenseType = 'client_expense';
      case ExpenseSection.approvals:
        status = 'pending_approval';
        expenseType = type;
      case ExpenseSection.cash:
        break;
    }
    return ExpensesListQuery(
      status: status,
      dateFrom: range == null ? null : _ymd(range.$1),
      dateTo: range == null ? null : _ymd(range.$2),
      q: q.isEmpty ? null : q,
      limit: limit,
      scopeMode: scope,
      expenseType: expenseType,
      excludeExpenseType: exclude,
      expenseSubtype: section == ExpenseSection.partners ? category : null,
      paymentMethod: payment,
      isReimbursable: reimbursable,
      sortBy: 'createdAt',
      sortOrder: 'desc',
    );
  }

  @override
  List<Object?> get props => [search, period, type, category, reimbursable];
}

bool belongsToCorporateCard(Expense e) =>
    (e.paymentMethod ?? '').trim().toLowerCase() == 'card' &&
    (e.expenseType ?? '').trim() != 'client_expense';

class ExpensesListResult extends Equatable {
  const ExpensesListResult({
    required this.items,
    int? total,
    this.totalAmountUzs,
  }) : total = total ?? items.length;

  final List<Expense> items;
  final int total;
  final double? totalAmountUzs;

  @override
  List<Object?> get props => [items, total, totalAmountUzs];
}

enum CashKind {
  set('Остаток'),
  expense('Расход'),
  topup('Пополнение');

  const CashKind(this.label);
  final String label;

  static CashKind fromApi(String? value) {
    switch ((value ?? '').trim()) {
      case 'expense':
        return CashKind.expense;
      case 'topup':
        return CashKind.topup;
      default:
        return CashKind.set;
    }
  }
}

class CashMovement extends Equatable {
  const CashMovement({
    required this.id,
    required this.kind,
    required this.amount,
    required this.balanceAfter,
    this.note = '',
    this.text = '',
    this.createdAt,
    this.expenseId,
  });

  final int id;
  final CashKind kind;
  final double amount;
  final double balanceAfter;
  final String note;
  final String text;
  final DateTime? createdAt;
  final String? expenseId;

  String get title {
    if (note.trim().isNotEmpty) return note.trim();
    if (text.trim().isNotEmpty) return text.trim();
    return kind.label;
  }

  @override
  List<Object?> get props => [
    id,
    kind,
    amount,
    balanceAfter,
    note,
    text,
    createdAt,
    expenseId,
  ];
}

class CashLedger extends Equatable {
  const CashLedger({
    required this.balance,
    required this.balanceSet,
    required this.history,
  });

  final double? balance;
  final bool balanceSet;
  final List<CashMovement> history;

  @override
  List<Object?> get props => [balance, balanceSet, history];
}
