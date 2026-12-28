import 'package:equatable/equatable.dart';

import 'tt_invoice_document.dart';

enum TtInvoiceStatus {
  draft('draft', 'Черновик'),
  sent('sent', 'Отправлен'),
  issued('issued', 'Выставлен'),
  viewed('viewed', 'Оплата в пути'),
  partialPaid('partial_paid', 'Частично оплачен'),
  paid('paid', 'Оплачен'),
  clientPaid('client_paid', 'Оплачен'),
  sendToOlga('send_to_olga', 'Ольге направить'),
  clientReview('client_review', 'На согласовании с Клиентом'),
  awaitingClient('awaiting_client', 'Жду подтверждения от клиента'),
  canceled('canceled', 'Отменён'),
  overdue('overdue', 'Просрочен');

  const TtInvoiceStatus(this.code, this.label);

  final String code;
  final String label;

  static TtInvoiceStatus parse(String raw) {
    final code = raw.trim().toLowerCase();
    if (code == 'cancelled') return canceled;
    return values.firstWhere((s) => s.code == code, orElse: () => draft);
  }
}

enum TtInvoiceLineKind {
  time('Время'),
  expense('Расход'),
  manual('Вручную'),
  fixedFee('Фикс. сумма');

  const TtInvoiceLineKind(this.label);

  final String label;

  static TtInvoiceLineKind parse(String raw) =>
      switch (raw.trim().toLowerCase()) {
        'time' => time,
        'expense' => expense,
        'fixed_fee' => fixedFee,
        _ => manual,
      };
}

class TtInvoiceLine extends Equatable {
  const TtInvoiceLine({
    required this.id,
    required this.kind,
    this.description = '',
    this.quantity = 0,
    this.unitAmount = 0,
    this.total = 0,
    this.workDate = '',
    this.sourceCurrency = '',
    this.sourceAmount,
    this.authorId = 0,
    this.taskName = '',
    this.expenseId = '',
  });

  final String id;
  final TtInvoiceLineKind kind;
  final String description;
  final double quantity;
  final double unitAmount;
  final double total;
  final String workDate;
  final String sourceCurrency;
  final double? sourceAmount;
  final int authorId;
  final String taskName;
  final String expenseId;

  bool get isZero => total.abs() < 1e-9;

  @override
  List<Object?> get props => [
    id,
    kind,
    description,
    quantity,
    unitAmount,
    total,
    workDate,
    sourceCurrency,
    sourceAmount,
    authorId,
    taskName,
    expenseId,
  ];
}

class TtInvoicePayment extends Equatable {
  const TtInvoicePayment({
    required this.id,
    required this.amount,
    this.method = '',
    this.note = '',
    this.paidAt = '',
  });

  final String id;
  final double amount;
  final String method;
  final String note;
  final String paidAt;

  @override
  List<Object?> get props => [id, amount, method, note, paidAt];
}

class TtInvoice extends Equatable {
  const TtInvoice({
    required this.id,
    required this.clientId,
    this.projectId = '',
    this.number = '',
    this.issueDate = '',
    this.dueDate = '',
    this.currency = 'USD',
    this.status = TtInvoiceStatus.draft,
    this.subtotal = 0,
    this.discountPercent = 0,
    this.taxPercent = 0,
    this.tax2Percent = 0,
    this.discountAmount = 0,
    this.taxAmount = 0,
    this.total = 0,
    this.paid = 0,
    this.balance = 0,
    this.commission = 0,
    this.pdfTotal,
    this.clientNote = '',
    this.internalNote = '',
    this.createdAt = '',
    this.lines = const [],
    this.payments = const [],
    this.needsPaymentDocument = false,
    this.paymentDocument = '',
    this.paymentDocumentAt = '',
    this.periodFrom = '',
    this.periodTo = '',
    this.document,
  });

  final String id;
  final String clientId;
  final String projectId;
  final String number;
  final String issueDate;
  final String dueDate;
  final String currency;
  final TtInvoiceStatus status;
  final double subtotal;
  final double discountPercent;
  final double taxPercent;
  final double tax2Percent;
  final double discountAmount;
  final double taxAmount;
  final double total;
  final double paid;
  final double balance;
  final double commission;
  final double? pdfTotal;
  final String clientNote;
  final String internalNote;
  final String createdAt;
  final List<TtInvoiceLine> lines;
  final List<TtInvoicePayment> payments;
  final bool needsPaymentDocument;
  final String paymentDocument;
  final String paymentDocumentAt;
  final String periodFrom;
  final String periodTo;
  final TtInvoiceDocument? document;

  String get title => number.isEmpty ? 'Без номера' : number;

  @override
  List<Object?> get props => [
    id,
    clientId,
    projectId,
    number,
    issueDate,
    dueDate,
    currency,
    status,
    subtotal,
    discountPercent,
    taxPercent,
    tax2Percent,
    discountAmount,
    taxAmount,
    total,
    paid,
    balance,
    commission,
    pdfTotal,
    clientNote,
    internalNote,
    createdAt,
    lines,
    payments,
    needsPaymentDocument,
    paymentDocument,
    paymentDocumentAt,
    periodFrom,
    periodTo,
    document,
  ];
}

class TtInvoiceFilters extends Equatable {
  const TtInvoiceFilters({
    this.clientId = '',
    this.projectId = '',
    this.dateFrom = '',
    this.dateTo = '',
  });

  final String clientId;
  final String projectId;
  final String dateFrom;
  final String dateTo;

  bool get hasDates => dateFrom.isNotEmpty || dateTo.isNotEmpty;

  bool get isEmpty => clientId.isEmpty && projectId.isEmpty && !hasDates;

  TtInvoiceFilters withClient(String id) =>
      TtInvoiceFilters(clientId: id, dateFrom: dateFrom, dateTo: dateTo);

  TtInvoiceFilters withProject(String id, {String? clientId}) =>
      TtInvoiceFilters(
        clientId: clientId ?? this.clientId,
        projectId: id,
        dateFrom: dateFrom,
        dateTo: dateTo,
      );

  TtInvoiceFilters withDates(String from, String to) => TtInvoiceFilters(
    clientId: clientId,
    projectId: projectId,
    dateFrom: from,
    dateTo: to,
  );

  @override
  List<Object?> get props => [clientId, projectId, dateFrom, dateTo];
}

class TtInvoicePage extends Equatable {
  const TtInvoicePage({
    required this.items,
    required this.total,
    this.blocked = false,
  });

  final List<TtInvoice> items;
  final int total;
  final bool blocked;

  @override
  List<Object?> get props => [items, total, blocked];
}

class TtInvoiceClient extends Equatable {
  const TtInvoiceClient({
    required this.id,
    required this.name,
    this.currency = '',
    this.archived = false,
  });

  final String id;
  final String name;
  final String currency;
  final bool archived;

  @override
  List<Object?> get props => [id, name, currency, archived];
}

class TtInvoiceProject extends Equatable {
  const TtInvoiceProject({
    required this.id,
    required this.clientId,
    required this.name,
    this.code = '',
    this.currency = '',
    this.closed = false,
    this.skipsConfirmation = false,
    this.extraFee = 0,
    this.extraFeeDescription = '',
  });

  final String id;
  final String clientId;
  final String name;
  final String code;
  final String currency;
  final bool closed;
  final bool skipsConfirmation;
  final double extraFee;
  final String extraFeeDescription;

  @override
  List<Object?> get props => [
    id,
    clientId,
    name,
    code,
    currency,
    closed,
    skipsConfirmation,
    extraFee,
    extraFeeDescription,
  ];
}

class TtInvoiceDirectory extends Equatable {
  const TtInvoiceDirectory({this.clients = const [], this.projects = const []});

  final List<TtInvoiceClient> clients;
  final List<TtInvoiceProject> projects;

  TtInvoiceClient? client(String id) {
    for (final c in clients) {
      if (c.id == id) return c;
    }
    return null;
  }

  TtInvoiceProject? project(String id) {
    for (final p in projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<TtInvoiceProject> projectsOf(String clientId) => [
    for (final p in projects)
      if (clientId.isEmpty || p.clientId == clientId) p,
  ];

  TtInvoiceDirectory get billable {
    final open = [
      for (final p in projects)
        if (!p.closed) p,
    ];
    final owners = {for (final p in open) p.clientId};
    return TtInvoiceDirectory(
      clients: [
        for (final c in clients)
          if (!c.archived && owners.contains(c.id)) c,
      ],
      projects: open,
    );
  }

  TtInvoiceDirectory withProject(TtInvoiceProject next) => TtInvoiceDirectory(
    clients: clients,
    projects: [for (final p in projects) p.id == next.id ? next : p],
  );

  @override
  List<Object?> get props => [clients, projects];
}

class TtUnbilledTime extends Equatable {
  const TtUnbilledTime({
    required this.id,
    required this.workDate,
    required this.hours,
    required this.amount,
    required this.currency,
    this.description = '',
    this.taskName = '',
    this.packageCovered = false,
    this.userId = 0,
    this.billableHours,
    this.flatFee = false,
  });

  final String id;
  final String workDate;
  final double hours;
  final double amount;
  final String currency;
  final String description;
  final String taskName;
  final bool packageCovered;
  final int userId;
  final double? billableHours;
  final bool flatFee;

  @override
  List<Object?> get props => [
    id,
    workDate,
    hours,
    amount,
    currency,
    description,
    taskName,
    packageCovered,
    userId,
    billableHours,
    flatFee,
  ];
}

class TtUnbilledExpense extends Equatable {
  const TtUnbilledExpense({
    required this.id,
    required this.date,
    required this.amountUsd,
    this.amountUzs = 0,
    this.description = '',
  });

  final String id;
  final String date;
  final double amountUsd;
  final double amountUzs;
  final String description;

  @override
  List<Object?> get props => [id, date, amountUsd, amountUzs, description];
}

class TtBlockingExpense extends Equatable {
  const TtBlockingExpense({
    required this.id,
    required this.status,
    this.date = '',
    this.description = '',
    this.amountUzs = 0,
  });

  final String id;
  final String status;
  final String date;
  final String description;
  final double amountUzs;

  @override
  List<Object?> get props => [id, status, date, description, amountUzs];
}

class TtServiceLine extends Equatable {
  const TtServiceLine({required this.description, required this.amount});

  final String description;
  final double amount;

  @override
  List<Object?> get props => [description, amount];
}

class TtInvoiceDraft extends Equatable {
  const TtInvoiceDraft({
    required this.clientId,
    required this.projectId,
    required this.issueDate,
    required this.dueDate,
    this.number = '',
    this.currency = '',
    this.timeIds = const [],
    this.expenseIds = const [],
    this.periodFrom = '',
    this.periodTo = '',
    this.skipConfirmation = false,
    this.extraFee,
    this.extraFeeDescription,
    this.services = const [],
  });

  final String clientId;
  final String projectId;
  final String issueDate;
  final String dueDate;
  final String number;
  final String currency;
  final List<String> timeIds;
  final List<String> expenseIds;
  final String periodFrom;
  final String periodTo;
  final bool skipConfirmation;
  final double? extraFee;
  final String? extraFeeDescription;
  final List<TtServiceLine> services;

  @override
  List<Object?> get props => [
    clientId,
    projectId,
    issueDate,
    dueDate,
    number,
    currency,
    timeIds,
    expenseIds,
    periodFrom,
    periodTo,
    skipConfirmation,
    extraFee,
    extraFeeDescription,
    services,
  ];
}

class TtInvoiceEdit extends Equatable {
  const TtInvoiceEdit({
    required this.issueDate,
    required this.dueDate,
    required this.taxPercent,
    required this.tax2Percent,
    required this.discountPercent,
    required this.clientNote,
    required this.internalNote,
    required this.extraFee,
    this.extraFeeDescription = '',
  });

  final String issueDate;
  final String dueDate;
  final double taxPercent;
  final double tax2Percent;
  final double discountPercent;
  final String clientNote;
  final String internalNote;
  final double extraFee;
  final String extraFeeDescription;

  @override
  List<Object?> get props => [
    issueDate,
    dueDate,
    taxPercent,
    tax2Percent,
    discountPercent,
    clientNote,
    internalNote,
    extraFee,
    extraFeeDescription,
  ];
}

class TtPaymentInput extends Equatable {
  const TtPaymentInput({
    this.amount,
    this.paidAt,
    this.method = '',
    this.note = '',
  });

  final double? amount;
  final DateTime? paidAt;
  final String method;
  final String note;

  @override
  List<Object?> get props => [amount, paidAt, method, note];
}

class TtInvoicePdf extends Equatable {
  const TtInvoicePdf({
    required this.id,
    required this.fileName,
    this.sizeBytes = 0,
    this.uploadedAt = '',
  });

  final String id;
  final String fileName;
  final int sizeBytes;
  final String uploadedAt;

  @override
  List<Object?> get props => [id, fileName, sizeBytes, uploadedAt];
}

class TtLocalPdf extends Equatable {
  const TtLocalPdf({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;

  @override
  List<Object?> get props => [path, name, sizeBytes];
}

class TtPartnerAmount extends Equatable {
  const TtPartnerAmount(this.partner, this.amount);

  final String partner;
  final double amount;

  @override
  List<Object?> get props => [partner, amount];
}

class TtCurrencyStats extends Equatable {
  const TtCurrencyStats({
    required this.currency,
    required this.invoiced,
    this.partners = const [],
  });

  final String currency;
  final double invoiced;
  final List<TtPartnerAmount> partners;

  double get partnersTotal => partners.fold(0, (sum, p) => sum + p.amount);

  @override
  List<Object?> get props => [currency, invoiced, partners];
}
