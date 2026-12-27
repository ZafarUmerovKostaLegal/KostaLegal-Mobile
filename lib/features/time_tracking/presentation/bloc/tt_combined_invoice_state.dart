part of 'tt_combined_invoice_cubit.dart';

typedef CombinedUnpaid = ({String project, List<TtBlockingExpense> expenses});

class CombinedOutcome extends Equatable {
  const CombinedOutcome({
    required this.id,
    this.count = 1,
    this.problems = const [],
  });

  final String id;
  final int count;
  final List<String> problems;

  @override
  List<Object?> get props => [id, count, problems];
}

class TtCombinedInvoiceState extends Equatable {
  const TtCombinedInvoiceState({
    required this.issueDate,
    required this.dueDate,
    required this.from,
    required this.to,
    this.loading = true,
    this.error,
    this.directory = const TtInvoiceDirectory(),
    this.confirmed = const [],
    this.payers = const [CombinedPayer(clientId: '', percent: 100)],
    this.evenSplit = true,
    this.projectIds = const [],
    this.allocation = CombinedAllocation.hours,
    this.layout = CombinedLayout.merged,
    this.skipOnce = false,
    this.templates = const [],
    this.templateId = '',
    this.feeTitle = '',
    this.loadingLines = false,
    this.packs,
    this.failures = const [],
    this.unpaid = const [],
    this.unsigned = const [],
    this.submitting = false,
    this.outcome,
    this.message,
    this.messageId = 0,
  });

  final bool loading;
  final String? error;
  final TtInvoiceDirectory directory;
  final List<TtPartnerConfirmation> confirmed;
  final String issueDate;
  final String dueDate;
  final String from;
  final String to;
  final List<CombinedPayer> payers;
  final bool evenSplit;
  final List<String> projectIds;
  final CombinedAllocation allocation;
  final CombinedLayout layout;
  final bool skipOnce;
  final List<CombinedTemplate> templates;
  final String templateId;
  final String feeTitle;
  final bool loadingLines;
  final List<CombinedPack>? packs;
  final List<String> failures;
  final List<CombinedUnpaid> unpaid;
  final List<String> unsigned;
  final bool submitting;
  final CombinedOutcome? outcome;
  final String? message;
  final int messageId;

  List<TtInvoiceClient> get clients => [
    for (final client in directory.clients)
      if (!client.archived) client,
  ];

  List<TtInvoiceProject> get openProjects => [
    for (final project in directory.projects)
      if (!project.closed) project,
  ];

  List<TtInvoiceProject> get projects => [
    for (final id in projectIds) ?directory.project(id),
  ];

  String clientName(String id) => directory.client(id)?.name ?? '';

  CombinedTemplate? get template =>
      templates.where((t) => t.id == templateId).firstOrNull;

  bool get split => payers.length > 1;

  List<CombinedPack> get loaded => packs ?? const [];

  bool get hasLines => loaded.any((pack) => !pack.isEmpty);

  String get currency => combinedCurrency(
    loaded,
    projects
        .map((p) => p.currency)
        .firstWhere((code) => code.isNotEmpty, orElse: () => ''),
  );

  List<CombinedShare> get shares =>
      combinedShares(loaded, allocation, currency);

  double get hours => [
    for (final pack in loaded) ...pack.time,
  ].fold(0, (sum, line) => sum + combinedHours(line));

  double get fees => ttRoundMoney(
    [
      for (final pack in loaded) ...pack.time,
    ].fold(0, (sum, line) => sum + line.amount),
  );

  double get expenses => ttRoundMoney(
    loaded.fold(
      0,
      (sum, pack) => sum + (ttExpensesIn(currency, pack.expenses) ?? 0),
    ),
  );

  double get total => ttRoundMoney(fees + expenses);

  List<double> get amounts => splitByPercents(total, [
    for (final payer in payers) evenSplit ? 1 : payer.percent,
  ]);

  int get leftOut => loaded.fold(0, (sum, pack) => sum + pack.unsigned);

  String? get moneyProblem =>
      hasLines ? combinedMoneyProblem(loaded, currency) : null;

  String? get problem {
    if (payers.first.clientId.isEmpty) return 'Выберите плательщика';
    if (projectIds.isEmpty) return 'Выберите хотя бы один проект';
    if (split) {
      if (splitProblem(payers) case final text?) return text;
    }
    if (packs == null) return 'Сначала загрузите часы';
    if (failures.isNotEmpty) {
      return 'Часть проектов не загрузилась. Повторите загрузку или уберите их';
    }
    if (unpaid.isNotEmpty) return 'Сначала закройте расходы проектов';
    if (unsigned.isNotEmpty) {
      return 'Не все отчёты подписаны партнёрами';
    }
    if (!hasLines) return 'За период нет невыставленных часов и расходов';
    if (moneyProblem case final text?) return text;
    if (amounts.any((amount) => amount <= 0)) {
      return 'Сумма счёта должна быть больше нуля';
    }
    return null;
  }

  TtCombinedInvoiceState copyWith({
    bool? loading,
    String? Function()? error,
    TtInvoiceDirectory? directory,
    List<TtPartnerConfirmation>? confirmed,
    String? issueDate,
    String? dueDate,
    String? from,
    String? to,
    List<CombinedPayer>? payers,
    bool? evenSplit,
    List<String>? projectIds,
    CombinedAllocation? allocation,
    CombinedLayout? layout,
    bool? skipOnce,
    List<CombinedTemplate>? templates,
    String? templateId,
    String? feeTitle,
    bool? loadingLines,
    List<CombinedPack>? Function()? packs,
    List<String>? failures,
    List<CombinedUnpaid>? unpaid,
    List<String>? unsigned,
    bool? submitting,
    CombinedOutcome? outcome,
    String? message,
  }) => TtCombinedInvoiceState(
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    directory: directory ?? this.directory,
    confirmed: confirmed ?? this.confirmed,
    issueDate: issueDate ?? this.issueDate,
    dueDate: dueDate ?? this.dueDate,
    from: from ?? this.from,
    to: to ?? this.to,
    payers: payers ?? this.payers,
    evenSplit: evenSplit ?? this.evenSplit,
    projectIds: projectIds ?? this.projectIds,
    allocation: allocation ?? this.allocation,
    layout: layout ?? this.layout,
    skipOnce: skipOnce ?? this.skipOnce,
    templates: templates ?? this.templates,
    templateId: templateId ?? this.templateId,
    feeTitle: feeTitle ?? this.feeTitle,
    loadingLines: loadingLines ?? this.loadingLines,
    packs: packs == null ? this.packs : packs(),
    failures: failures ?? this.failures,
    unpaid: unpaid ?? this.unpaid,
    unsigned: unsigned ?? this.unsigned,
    submitting: submitting ?? this.submitting,
    outcome: outcome ?? this.outcome,
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
  );

  @override
  List<Object?> get props => [
    loading,
    error,
    directory,
    confirmed,
    issueDate,
    dueDate,
    from,
    to,
    payers,
    evenSplit,
    projectIds,
    allocation,
    layout,
    skipOnce,
    templates,
    templateId,
    feeTitle,
    loadingLines,
    packs,
    failures,
    unpaid,
    unsigned,
    submitting,
    outcome,
    message,
    messageId,
  ];
}
