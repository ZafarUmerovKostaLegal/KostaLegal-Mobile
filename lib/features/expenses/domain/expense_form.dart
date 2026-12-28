import 'package:equatable/equatable.dart';

import 'entities/expense.dart';
import 'entities/expense_sections.dart';
import 'expense_money.dart';

const clientExpenseType = 'client_expense';
const partnerExpenseType = 'partner_expense';
const companyExpenseType = 'company_expense';

enum ExpenseFormScope {
  company,
  partner,
  client;

  static ExpenseFormScope forSection(ExpenseSection section) =>
      switch (section) {
        ExpenseSection.partners => partner,
        ExpenseSection.clients => client,
        _ => company,
      };
}

Map<String, String> expenseFormTypes({
  required ExpenseFormScope scope,
  required bool canUseCompanyType,
  String? current,
}) {
  bool offered(String type) => switch (scope) {
    ExpenseFormScope.partner => type == partnerExpenseType,
    ExpenseFormScope.client => type == clientExpenseType,
    ExpenseFormScope.company => switch (type) {
      partnerExpenseType => false,
      companyExpenseType => canUseCompanyType,
      _ => true,
    },
  };
  return {
    for (final MapEntry(:key, :value) in ExpenseCatalog.types.entries)
      if (key == current || offered(key)) key: value,
  };
}

DateTime expenseDay(DateTime d) => DateTime(d.year, d.month, d.day);

class ExpenseFormValues extends Equatable {
  const ExpenseFormValues({
    required this.date,
    this.description = '',
    this.type,
    this.subtype,
    this.partnerId,
    this.reimbursable = false,
    this.currency = 'UZS',
    this.amount = '',
    this.anchorUzs,
    this.cbu,
    this.ownRate,
    this.ownRateDate,
    this.payment,
    this.card = '',
    this.projectId,
    this.categoryId,
    this.vendor = '',
    this.businessPurpose,
    this.comment = '',
  });

  factory ExpenseFormValues.blank(ExpenseFormScope scope, DateTime today) =>
      ExpenseFormValues(
        date: expenseDay(today),
        type: switch (scope) {
          ExpenseFormScope.partner => partnerExpenseType,
          ExpenseFormScope.client => clientExpenseType,
          ExpenseFormScope.company => null,
        },
      );

  factory ExpenseFormValues.of(Expense e, DateTime today) {
    final date = expenseDay(e.date ?? today);
    final rate = e.exchangeRate ?? 0;
    return ExpenseFormValues(
      date: date,
      description: e.description,
      type: _text(e.expenseType),
      subtype: _text(e.expenseSubtype),
      partnerId: e.partnerUserId,
      reimbursable: e.isReimbursable,
      amount: e.amount > 0 ? expenseMoneyText(e.amount) : '',
      anchorUzs: e.amount > 0 ? e.amount : null,
      ownRate: rate > 1 ? rate : null,
      ownRateDate: rate > 1 ? date : null,
      payment: _text(e.paymentMethod)?.toLowerCase(),
      card: formatExpenseCard(e.reimbursementCardNumber),
      projectId: _text(e.projectId),
      categoryId: _text(e.expenseCategoryId),
      vendor: e.vendor ?? '',
      businessPurpose: _text(e.businessPurpose),
      comment: e.comment ?? '',
    );
  }

  final DateTime date;
  final String description;
  final String? type;
  final String? subtype;
  final int? partnerId;
  final bool reimbursable;
  final String currency;
  final String amount;
  final double? anchorUzs;
  final CbuRates? cbu;
  final double? ownRate;
  final DateTime? ownRateDate;
  final String? payment;
  final String card;
  final String? projectId;
  final String? categoryId;
  final String vendor;
  final String? businessPurpose;
  final String comment;

  static String? _text(String? value) {
    final text = (value ?? '').trim();
    return text.isEmpty ? null : text;
  }

  bool get isClient => type == clientExpenseType;

  bool get isPartner => type == partnerExpenseType;

  bool get usesCard => payment == 'cash';

  bool get usesOwnRate => ownRate != null && ownRateDate == date;

  double? get uzsPerUsd => usesOwnRate ? ownRate : cbu?.uzsPerUsd;

  double? get foreignPerUsd =>
      needsForeignUsdRate(currency) ? cbu?.foreignPerUsd(currency) : null;

  double? get _anchoredAmount {
    final anchor = anchorUzs;
    if (anchor == null) return null;
    return amountFromUzs(
      uzs: anchor,
      currency: currency,
      uzsPerUsd: uzsPerUsd ?? 0,
      foreignPerUsd: foreignPerUsd,
    );
  }

  double get amountUzs {
    final typed = parseExpenseMoney(amount) ?? 0;
    if (typed <= 0) return 0;
    if (currency != 'UZS' && roundMoney(typed) == _anchoredAmount) {
      return roundMoney(anchorUzs!);
    }
    return computeAmountUzs(
      currency: currency,
      amount: typed,
      uzsPerUsd: uzsPerUsd ?? 0,
      foreignPerUsd: foreignPerUsd,
    );
  }

  double? get equivalentUsd {
    final typed = parseExpenseMoney(amount) ?? 0;
    if (typed <= 0) return null;
    if (currency == 'USD') return typed;
    final rate = uzsPerUsd ?? 0;
    final uzs = amountUzs;
    return rate > 0 && uzs > 0 ? roundMoney(uzs / rate) : null;
  }

  ExpenseFormValues _copy({
    DateTime? date,
    String? description,
    String? type,
    String? Function()? subtype,
    int? Function()? partnerId,
    bool? reimbursable,
    String? currency,
    String? amount,
    double? Function()? anchorUzs,
    CbuRates? Function()? cbu,
    String? payment,
    String? card,
    String? Function()? projectId,
    String? Function()? categoryId,
    String? vendor,
    String? comment,
  }) => ExpenseFormValues(
    date: date ?? this.date,
    description: description ?? this.description,
    type: type ?? this.type,
    subtype: subtype == null ? this.subtype : subtype(),
    partnerId: partnerId == null ? this.partnerId : partnerId(),
    reimbursable: reimbursable ?? this.reimbursable,
    currency: currency ?? this.currency,
    amount: amount ?? this.amount,
    anchorUzs: anchorUzs == null ? this.anchorUzs : anchorUzs(),
    cbu: cbu == null ? this.cbu : cbu(),
    ownRate: ownRate,
    ownRateDate: ownRateDate,
    payment: payment ?? this.payment,
    card: card ?? this.card,
    projectId: projectId == null ? this.projectId : projectId(),
    categoryId: categoryId == null ? this.categoryId : categoryId(),
    vendor: vendor ?? this.vendor,
    businessPurpose: businessPurpose,
    comment: comment ?? this.comment,
  );

  ExpenseFormValues withDescription(String value) => _copy(description: value);

  ExpenseFormValues withComment(String value) => _copy(comment: value);

  ExpenseFormValues withVendor(String value) => _copy(vendor: value);

  ExpenseFormValues withCard(String value) => _copy(card: value);

  ExpenseFormValues withSubtype(String value) => _copy(subtype: () => value);

  ExpenseFormValues withPartner(int? value) => _copy(partnerId: () => value);

  ExpenseFormValues withCategory(String? value) =>
      _copy(categoryId: () => value);

  ExpenseFormValues withPayment(String value) =>
      _copy(payment: value, card: value == 'cash' ? null : '');

  ExpenseFormValues withType(String value, DateTime today) {
    if (value == type) return this;
    final partner = value == partnerExpenseType;
    final client = value == clientExpenseType;
    return _copy(
      type: value,
      date: client ? expenseDay(today) : null,
      subtype: partner ? null : () => null,
      partnerId: partner ? null : () => null,
      projectId: client ? null : () => null,
      categoryId: client ? null : () => null,
      vendor: client ? null : '',
      comment: client ? null : '',
    );
  }

  ExpenseFormValues withReimbursable(bool value) => value
      ? _copy(reimbursable: true)
      : _copy(
          reimbursable: false,
          projectId: () => null,
          categoryId: () => null,
          vendor: '',
          comment: '',
        );

  ExpenseFormValues withProject(ExpenseProjectOption? project) =>
      project?.id == projectId
      ? this
      : _copy(
          projectId: () => project?.id,
          categoryId: () => null,
          vendor: project?.client ?? '',
        );

  ExpenseFormValues withAmount(String value) => _copy(
    amount: value,
    anchorUzs: currency == 'UZS' ? () => parseExpenseMoney(value) : null,
  );

  ExpenseFormValues _converted(ExpenseFormValues next, double uzs) {
    if (uzs <= 0) return next;
    final anchored = next._copy(anchorUzs: () => uzs);
    final shown = anchored._anchoredAmount;
    if (shown == null) return next;
    return anchored._copy(
      amount: next.currency == 'UZS'
          ? expenseMoneyText(shown)
          : shown.toStringAsFixed(2),
    );
  }

  ExpenseFormValues withCurrency(String value) => value == currency
      ? this
      : _converted(_copy(currency: value, anchorUzs: () => null), amountUzs);

  ExpenseFormValues withRates(CbuRates? value) =>
      _keepingSum(_copy(cbu: () => value));

  ExpenseFormValues withDate(DateTime value) {
    final day = expenseDay(value);
    return day == date ? this : _keepingSum(_copy(date: day, cbu: () => null));
  }

  ExpenseFormValues _keepingSum(ExpenseFormValues next) {
    final typed = parseExpenseMoney(amount) ?? 0;
    final anchored = _anchoredAmount;
    final kept =
        currency != 'UZS' &&
        anchorUzs != null &&
        (anchored == null || roundMoney(typed) == anchored);
    if (kept) return _converted(next, anchorUzs!);
    return currency == 'UZS' ? next : next._copy(anchorUzs: () => null);
  }

  ExpenseInput toInput() => ExpenseInput(
    amount: amountUzs,
    description: description.trim(),
    date: date,
    expenseType: type ?? '',
    isReimbursable: reimbursable,
    paymentMethod: payment ?? '',
    exchangeRate: uzsPerUsd ?? 0,
    expenseSubtype: isPartner ? subtype : null,
    partnerUserId: isPartner ? partnerId : null,
    reimbursementCardNumber: usesCard ? cardDigits(card) : null,
    projectId: isClient ? projectId : null,
    expenseCategoryId: isClient ? categoryId : null,
    vendor: isClient ? _text(vendor) : null,
    businessPurpose: businessPurpose,
    comment: _text(comment),
  );

  @override
  List<Object?> get props => [
    date,
    description,
    type,
    subtype,
    partnerId,
    reimbursable,
    currency,
    amount,
    anchorUzs,
    cbu,
    ownRate,
    ownRateDate,
    payment,
    card,
    projectId,
    categoryId,
    vendor,
    businessPurpose,
    comment,
  ];
}

enum ExpenseField {
  type,
  subtype,
  description,
  date,
  amount,
  rate,
  payment,
  card,
  project,
  category,
  comment,
  documents,
}

class ExpenseFormFiles extends Equatable {
  const ExpenseFormFiles({
    this.existing = const [],
    this.documents = 0,
    this.receipts = 0,
  });

  final List<ExpenseAttachment> existing;
  final int documents;
  final int receipts;

  int get total => existing.length + documents + receipts;

  bool get hasPaymentDocument =>
      documents > 0 ||
      existing.any((a) => a.kind == ExpenseFileKind.document) ||
      (existing.isNotEmpty &&
          receipts == 0 &&
          existing.every((a) => a.kind == ExpenseFileKind.legacy));

  @override
  List<Object?> get props => [existing, documents, receipts];
}

Map<ExpenseField, String> validateExpenseForm(
  ExpenseFormValues v, {
  required bool forSubmit,
  required DateTime today,
  ExpenseFormFiles files = const ExpenseFormFiles(),
  int categories = 0,
  String? rateError,
}) {
  final e = <ExpenseField, String>{};
  if (v.type == null) e[ExpenseField.type] = 'Выберите тип расхода';
  if (v.isPartner && v.subtype == null) {
    e[ExpenseField.subtype] = 'Выберите категорию расхода партнёра';
  }
  if (v.description.trim().isEmpty) {
    e[ExpenseField.description] = 'Обязательное поле';
  }
  if (v.date.isAfter(expenseDay(today))) {
    e[ExpenseField.date] = 'Дата не может быть в будущем';
  }
  if ((parseExpenseMoney(v.amount) ?? 0) <= 0) {
    e[ExpenseField.amount] = 'Укажите сумму больше 0';
  }
  if ((v.uzsPerUsd ?? 0) <= 0) {
    e[ExpenseField.rate] = rateError ?? 'Подождите загрузки курса ЦБ РУз';
  } else if (needsForeignUsdRate(v.currency) && (v.foreignPerUsd ?? 0) <= 0) {
    e[ExpenseField.rate] =
        rateError ?? 'Нет курса ЦБ РУз для ${v.currency} на эту дату';
  }
  if (v.payment == null) e[ExpenseField.payment] = 'Выберите способ оплаты';
  if (v.usesCard) {
    if (expenseCardProblem(v.card) case final problem?) {
      e[ExpenseField.card] = problem;
    }
  }
  if (files.total > expenseAttachmentMaxCount) {
    e[ExpenseField.documents] = expenseAttachmentCountMessage;
  }
  if (!forSubmit || !v.reimbursable || v.isPartner) return e;
  if (!files.hasPaymentDocument) {
    e.putIfAbsent(
      ExpenseField.documents,
      () => 'Для возмещаемого расхода приложите документ для оплаты',
    );
  }
  if (v.isClient && v.projectId == null) {
    e[ExpenseField.project] = 'Выберите проект';
  }
  if (v.isClient &&
      v.projectId != null &&
      categories > 0 &&
      v.categoryId == null) {
    e[ExpenseField.category] = 'Выберите категорию расхода';
  }
  if (v.type == 'other' && v.comment.trim().isEmpty) {
    e[ExpenseField.comment] = 'Для типа «Прочее» укажите комментарий';
  }
  return e;
}

List<ExpenseProjectOption> searchExpenseProjects(
  List<ExpenseProjectOption> projects,
  String query,
) {
  final words = query.toLowerCase().split(RegExp(r'\s+'));
  return [
    for (final p in projects)
      if (words.every(
        '${p.client} ${p.name} ${p.code ?? ''}'.toLowerCase().contains,
      ))
        p,
  ];
}

class ApprovalRouting extends Equatable {
  const ApprovalRouting({this.lowLimitUzs});

  final double? lowLimitUzs;

  @override
  List<Object?> get props => [lowLimitUzs];
}

String? approvalRoutingHint(
  ApprovalRouting? routing,
  double amountUzs,
  String Function(double value) format,
) {
  final limit = routing?.lowLimitUzs;
  if (limit == null) return null;
  final label = '${format(limit)} UZS';
  if (amountUzs <= 0) {
    return 'До $label включительно заявка уходит согласующим малых расходов; '
        'свыше — обычным.';
  }
  return amountUzs <= limit
      ? 'Сумма до $label — заявка уйдёт согласующим малых расходов.'
      : 'Сумма больше $label — заявка уйдёт обычным согласующим.';
}
