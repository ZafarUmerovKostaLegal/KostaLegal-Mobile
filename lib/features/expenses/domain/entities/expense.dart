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

class ExpenseInput extends Equatable {
  const ExpenseInput({
    required this.amount,
    required this.description,
    required this.date,
    required this.expenseType,
    required this.isReimbursable,
    required this.paymentMethod,
    required this.exchangeRate,
    this.expenseSubtype,
    this.partnerUserId,
    this.reimbursementCardNumber,
    this.projectId,
    this.expenseCategoryId,
    this.vendor,
    this.businessPurpose,
    this.comment,
  });

  final double amount;
  final String description;
  final DateTime date;
  final String expenseType;
  final bool isReimbursable;
  final String paymentMethod;
  final double exchangeRate;
  final String? expenseSubtype;
  final int? partnerUserId;
  final String? reimbursementCardNumber;
  final String? projectId;
  final String? expenseCategoryId;
  final String? vendor;
  final String? businessPurpose;
  final String? comment;

  @override
  List<Object?> get props => [
    amount,
    description,
    date,
    expenseType,
    isReimbursable,
    paymentMethod,
    exchangeRate,
    expenseSubtype,
    partnerUserId,
    reimbursementCardNumber,
    projectId,
    expenseCategoryId,
    vendor,
    businessPurpose,
    comment,
  ];
}

enum ExpenseFileKind {
  document('payment_document', 'Документ для оплаты'),
  receipt('payment_receipt', 'Квитанция об оплате'),
  legacy('', 'Вложение');

  const ExpenseFileKind(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static ExpenseFileKind fromApi(String? value) => values.firstWhere(
    (kind) => kind.apiValue == (value ?? '').trim(),
    orElse: () => legacy,
  );
}

class ExpenseAttachment extends Equatable {
  const ExpenseAttachment({
    required this.id,
    required this.name,
    this.size = 0,
    this.kind = ExpenseFileKind.legacy,
    this.uploadedAt,
  });

  final String id;
  final String name;
  final int size;
  final ExpenseFileKind kind;
  final DateTime? uploadedAt;

  @override
  List<Object?> get props => [id, name, size, kind, uploadedAt];
}

class ExpenseStatusChange extends Equatable {
  const ExpenseStatusChange({
    required this.status,
    required this.userId,
    this.comment,
    this.at,
  });

  final ExpenseStatus status;
  final int userId;
  final String? comment;
  final DateTime? at;

  @override
  List<Object?> get props => [status, userId, comment, at];
}

class ExpensePerson extends Equatable {
  const ExpensePerson({required this.id, required this.name, this.email});

  final int id;
  final String name;
  final String? email;

  @override
  List<Object?> get props => [id, name, email];
}

class ExpenseProjectOption extends Equatable {
  const ExpenseProjectOption({
    required this.id,
    required this.name,
    required this.client,
    this.code,
  });

  final String id;
  final String name;
  final String client;
  final String? code;

  @override
  List<Object?> get props => [id, name, client, code];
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
    this.authorUserId,
    this.partnerUserId,
    this.awaitingReimbursement = false,
    this.awaitingPayment = false,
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
  final int? authorUserId;
  final int? partnerUserId;
  final bool awaitingReimbursement;
  final bool awaitingPayment;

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
        authorUserId: authorUserId,
        partnerUserId: partnerUserId,
        awaitingReimbursement: awaitingReimbursement,
        awaitingPayment: awaitingPayment,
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
    authorUserId,
    partnerUserId,
    awaitingReimbursement,
    awaitingPayment,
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
    this.reimbursementCardNumber,
    this.attachments = const [],
    this.history = const [],
    this.approvedBy,
    this.approvedAt,
    this.paidBy,
    this.paidAt,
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
  final String? reimbursementCardNumber;
  final List<ExpenseAttachment> attachments;
  final List<ExpenseStatusChange> history;
  final ExpensePerson? approvedBy;
  final DateTime? approvedAt;
  final ExpensePerson? paidBy;
  final DateTime? paidAt;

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
      reimbursementCardNumber: reimbursementCardNumber,
      attachments: attachments,
      history: history,
      approvedBy: approvedBy,
      approvedAt: approvedAt,
      paidBy: paidBy,
      paidAt: paidAt,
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
    reimbursementCardNumber,
    attachments,
    history,
    approvedBy,
    approvedAt,
    paidBy,
    paidAt,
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
