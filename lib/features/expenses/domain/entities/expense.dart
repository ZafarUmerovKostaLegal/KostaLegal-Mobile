import 'package:equatable/equatable.dart';

enum ExpenseStatus {
  draft('draft'),
  pendingApproval('pending_approval'),
  revisionRequired('revision_required'),
  approved('approved'),
  rejected('rejected'),
  paid('paid'),
  closed('closed'),
  notReimbursable('not_reimbursable'),
  withdrawn('withdrawn'),
  unknown('unknown');

  const ExpenseStatus(this.apiValue);
  final String apiValue;

  static ExpenseStatus fromApi(String? value) {
    final raw = (value ?? '').trim().toLowerCase();
    if (raw.isEmpty) return ExpenseStatus.unknown;
    for (final s in ExpenseStatus.values) {
      if (s.apiValue == raw) return s;
    }
    return ExpenseStatus.unknown;
  }

  String get label {
    switch (this) {
      case ExpenseStatus.draft:
        return 'Черновик';
      case ExpenseStatus.pendingApproval:
        return 'На согласовании';
      case ExpenseStatus.revisionRequired:
        return 'На доработку';
      case ExpenseStatus.approved:
        return 'Одобрено';
      case ExpenseStatus.rejected:
        return 'Отказано';
      case ExpenseStatus.paid:
        return 'Оплачено';
      case ExpenseStatus.closed:
        return 'Закрыто';
      case ExpenseStatus.notReimbursable:
        return 'Невозмещаемый';
      case ExpenseStatus.withdrawn:
        return 'Отозвана';
      case ExpenseStatus.unknown:
        return 'Статус';
    }
  }
}

enum ExpenseAction {
  submit('submit'),
  approve('approve'),
  reject('reject'),
  withdraw('withdraw'),
  pay('pay'),
  close('close'),
  revise('revise'),
  unpay('unpay'),
  unapprove('unapprove');

  const ExpenseAction(this.path);
  final String path;

  String get label {
    switch (this) {
      case ExpenseAction.submit:
        return 'Отправить';
      case ExpenseAction.approve:
        return 'Одобрить';
      case ExpenseAction.reject:
        return 'Отклонить';
      case ExpenseAction.withdraw:
        return 'Отозвать';
      case ExpenseAction.pay:
        return 'Оплатить';
      case ExpenseAction.close:
        return 'Закрыть';
      case ExpenseAction.revise:
        return 'На доработку';
      case ExpenseAction.unpay:
        return 'Отменить оплату';
      case ExpenseAction.unapprove:
        return 'Снять согласование';
    }
  }

  bool get needsReason => switch (this) {
    reject || revise || unpay || unapprove => true,
    _ => false,
  };

  String get reasonField => this == reject ? 'reason' : 'comment';
}

class CreateExpenseParams extends Equatable {
  const CreateExpenseParams({
    required this.amount,
    required this.description,
    required this.date,
    this.currency = 'UZS',
    this.expenseType = 'other',
    this.isReimbursable = true,
    this.paymentMethod = 'cash',
    this.exchangeRate = 1,
    this.reimbursementCardNumber,
    this.projectId,
    this.expenseCategoryId,
    this.vendor,
    this.comment,
  });

  final double amount;
  final String description;
  final DateTime date;
  final String currency;
  final String expenseType;
  final bool isReimbursable;
  final String paymentMethod;
  final double exchangeRate;
  final String? reimbursementCardNumber;
  final String? projectId;
  final String? expenseCategoryId;
  final String? vendor;
  final String? comment;

  @override
  List<Object?> get props => [
    amount,
    description,
    date,
    currency,
    expenseType,
    isReimbursable,
    paymentMethod,
    exchangeRate,
    reimbursementCardNumber,
    projectId,
    expenseCategoryId,
    vendor,
    comment,
  ];
}

class UpdateExpenseParams extends Equatable {
  const UpdateExpenseParams({
    required this.amount,
    required this.description,
    required this.date,
    this.comment = '',
  });

  final double amount;
  final String description;
  final DateTime? date;
  final String comment;

  @override
  List<Object?> get props => [amount, description, date, comment];
}

class ExpensesListQuery extends Equatable {
  const ExpensesListQuery({
    this.status,
    this.dateFrom,
    this.dateTo,
    this.q,
    this.projectId,
    this.skip,
    this.limit = 100,
    this.scopeMode,
    this.expenseType,
    this.excludeExpenseType,
    this.expenseSubtype,
    this.paymentMethod,
    this.isReimbursable,
    this.sortBy,
    this.sortOrder,
  });

  final String? status;
  final String? dateFrom;
  final String? dateTo;
  final String? q;
  final String? projectId;
  final int? skip;
  final int limit;

  final String? scopeMode;
  final String? expenseType;
  final String? excludeExpenseType;
  final String? expenseSubtype;
  final String? paymentMethod;
  final bool? isReimbursable;
  final String? sortBy;
  final String? sortOrder;

  ExpensesListQuery page({required int skip, required int limit}) =>
      ExpensesListQuery(
        status: status,
        dateFrom: dateFrom,
        dateTo: dateTo,
        q: q,
        projectId: projectId,
        skip: skip,
        limit: limit,
        scopeMode: scopeMode,
        expenseType: expenseType,
        excludeExpenseType: excludeExpenseType,
        expenseSubtype: expenseSubtype,
        paymentMethod: paymentMethod,
        isReimbursable: isReimbursable,
        sortBy: sortBy,
        sortOrder: sortOrder,
      );

  @override
  List<Object?> get props => [
    status,
    dateFrom,
    dateTo,
    q,
    projectId,
    skip,
    limit,
    scopeMode,
    expenseType,
    excludeExpenseType,
    expenseSubtype,
    paymentMethod,
    isReimbursable,
    sortBy,
    sortOrder,
  ];
}

class Expense extends Equatable {
  const Expense({
    required this.id,
    required this.amount,
    required this.currency,
    required this.status,
    required this.description,
    this.projectName,
    this.projectId,
    this.date,
    this.authorName,
    this.createdByUserId = 0,
    this.expenseType,
    this.expenseSubtype,
    this.paymentMethod,
    this.isReimbursable = true,
    this.vendor,
    this.comment,
    this.rejectionReason,
    this.equivalentAmount,
    this.exchangeRate,
    this.attachmentsCount = 0,
    this.expenseCategoryId,
    this.authorEmail,
    this.partnerName,
    this.partnerEmail,
    this.partnerUserId,
    this.businessPurpose,
    this.createdAt,
  });

  final String id;
  final double amount;
  final String currency;
  final ExpenseStatus status;
  final String description;
  final String? projectName;
  final String? projectId;
  final DateTime? date;
  final String? authorName;
  final int createdByUserId;
  final String? expenseType;
  final String? expenseSubtype;
  final String? paymentMethod;
  final bool isReimbursable;
  final String? vendor;
  final String? comment;
  final String? rejectionReason;
  final double? equivalentAmount;
  final double? exchangeRate;
  final int attachmentsCount;
  final String? expenseCategoryId;
  final String? authorEmail;
  final String? partnerName;
  final String? partnerEmail;
  final int? partnerUserId;
  final String? businessPurpose;
  final DateTime? createdAt;

  String get statusLabel => status.label;

  String get formattedAmount {
    final whole = amount.truncateToDouble() == amount;
    final raw = whole ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);
    final parts = raw.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
    final body = parts.length == 1 ? intPart : '$intPart,${parts[1]}';
    return '$body $currency';
  }

  String get title {
    final d = description.trim();
    if (d.isNotEmpty) return d;
    if (projectName != null && projectName!.trim().isNotEmpty) {
      return projectName!.trim();
    }
    return 'Без описания';
  }

  Expense copyWith({
    ExpenseStatus? status,
    String? description,
    String? rejectionReason,
  }) {
    return Expense(
      id: id,
      amount: amount,
      currency: currency,
      status: status ?? this.status,
      description: description ?? this.description,
      projectName: projectName,
      projectId: projectId,
      date: date,
      authorName: authorName,
      createdByUserId: createdByUserId,
      expenseType: expenseType,
      expenseSubtype: expenseSubtype,
      paymentMethod: paymentMethod,
      isReimbursable: isReimbursable,
      vendor: vendor,
      comment: comment,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      equivalentAmount: equivalentAmount,
      exchangeRate: exchangeRate,
      attachmentsCount: attachmentsCount,
      expenseCategoryId: expenseCategoryId,
      authorEmail: authorEmail,
      partnerName: partnerName,
      partnerEmail: partnerEmail,
      partnerUserId: partnerUserId,
      businessPurpose: businessPurpose,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    amount,
    currency,
    status,
    description,
    projectName,
    projectId,
    date,
    authorName,
    createdByUserId,
    expenseType,
    expenseSubtype,
    paymentMethod,
    isReimbursable,
    vendor,
    comment,
    rejectionReason,
    equivalentAmount,
    exchangeRate,
    attachmentsCount,
    expenseCategoryId,
    authorEmail,
    partnerName,
    partnerEmail,
    partnerUserId,
    businessPurpose,
    createdAt,
  ];
}

class ExpenseCategoryOption extends Equatable {
  const ExpenseCategoryOption({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

class CbuRates extends Equatable {
  const CbuRates({required this.uzsPerUsd, this.uzsPerUnit = const {}});

  final double uzsPerUsd;
  final Map<String, double> uzsPerUnit;

  double? foreignPerUsd(String currency) {
    final unit = uzsPerUnit[currency.toUpperCase()];
    if (unit == null || unit <= 0 || uzsPerUsd <= 0) return null;
    return uzsPerUsd / unit;
  }

  @override
  List<Object?> get props => [uzsPerUsd, uzsPerUnit];
}
