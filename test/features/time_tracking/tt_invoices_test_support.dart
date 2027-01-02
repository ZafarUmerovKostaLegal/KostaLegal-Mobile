import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_combined_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_invoices_repository.dart';

const invoiceDirectory = TtInvoiceDirectory(
  clients: [
    TtInvoiceClient(id: 'k1', name: 'Акме Групп', currency: 'USD'),
    TtInvoiceClient(id: 'k2', name: 'Бета Инвест', currency: 'UZS'),
  ],
  projects: [
    TtInvoiceProject(
      id: 'p1',
      clientId: 'k1',
      name: 'Сделка Альфа',
      currency: 'USD',
    ),
    TtInvoiceProject(
      id: 'p2',
      clientId: 'k2',
      name: 'Абонентское сопровождение',
      currency: 'USD',
      skipsConfirmation: true,
      extraFee: 500,
      extraFeeDescription: 'Абонентская плата',
    ),
    TtInvoiceProject(id: 'p3', clientId: 'k1', name: 'Корпоративный спор'),
  ],
);

TtInvoice sampleInvoice({
  String id = 'i1',
  String number = 'INV-2026-0147',
  TtInvoiceStatus status = TtInvoiceStatus.draft,
  double total = 4850,
  double paid = 0,
  double commission = 0,
  String internalNote = '',
  bool needsDocument = false,
  String document = '',
  List<TtInvoiceLine>? lines,
  List<TtInvoicePayment> payments = const [],
}) => TtInvoice(
  id: id,
  clientId: 'k1',
  projectId: 'p1',
  number: number,
  issueDate: '2026-12-18',
  dueDate: '2027-01-17',
  status: status,
  subtotal: total,
  total: total,
  paid: paid,
  commission: commission,
  balance: total - paid - commission,
  internalNote: internalNote,
  createdAt: '2026-12-18T09:00:00Z',
  needsPaymentDocument: needsDocument,
  paymentDocument: document,
  periodFrom: '2026-12-01',
  periodTo: '2026-12-31',
  payments: payments,
  lines:
      lines ??
      const [
        TtInvoiceLine(
          id: 'l1',
          kind: TtInvoiceLineKind.time,
          description: 'Анализ документов - Подготовка позиции по делу',
          quantity: 8,
          unitAmount: 200,
          total: 1600,
          workDate: '2026-12-10',
        ),
        TtInvoiceLine(
          id: 'l2',
          kind: TtInvoiceLineKind.expense,
          description: 'Государственная пошлина',
          quantity: 1,
          unitAmount: 250,
          total: 250,
          workDate: '2026-12-12',
        ),
      ],
);

const unbilledTimeSample = [
  TtUnbilledTime(
    id: 't1',
    workDate: '2026-12-10',
    hours: 2,
    amount: 400,
    currency: 'USD',
    description: 'Подготовка позиции по делу',
    taskName: 'Анализ документов',
  ),
  TtUnbilledTime(
    id: 't2',
    workDate: '2026-12-11',
    hours: 3.5,
    amount: 700,
    currency: 'USD',
    description: 'Встреча с клиентом',
  ),
];

const unbilledExpenseSample = [
  TtUnbilledExpense(
    id: 'e1',
    date: '2026-12-12',
    amountUsd: 50,
    amountUzs: 600000,
    description: 'Нотариус',
  ),
];

class FakeInvoices implements TtInvoicesRepository {
  FakeInvoices({List<TtInvoice>? invoices, this.directory = invoiceDirectory})
    : invoices = invoices ?? [sampleInvoice()];

  List<TtInvoice> invoices;
  TtInvoiceDirectory directory;
  bool blocked = false;
  int? total;
  TtInvoicePdf? pdf;
  List<TtUnbilledTime> time = unbilledTimeSample;
  List<TtUnbilledExpense> expenses = unbilledExpenseSample;
  List<TtBlockingExpense> blocking = const [];
  Set<String> signedIds = const {};
  Object? signedError;
  List<TtCurrencyStats> stats = const [
    TtCurrencyStats(
      currency: 'USD',
      invoiced: 48500,
      partners: [TtPartnerAmount('AAA', 30000), TtPartnerAmount('VGB', 18500)],
    ),
    TtCurrencyStats(currency: 'EUR', invoiced: 8400),
  ];
  Object? loadError;
  Object? actionError;
  TtInvoice Function(TtInvoice invoice, String action)? onAction;

  final calls = <Object?>[];
  final listed = <({TtInvoiceFilters filters, int offset})>[];
  final drafts = <TtInvoiceDraft>[];
  final edits = <TtInvoiceEdit>[];
  final payments = <TtPaymentInput>[];
  final combined = <CombinedDraft>[];
  final attached = <String, CombinedReport>{};
  final timeOf = <String, List<TtUnbilledTime>>{};
  final expensesOf = <String, List<TtUnbilledExpense>>{};
  final brokenProjects = <String>{};
  final brokenClients = <String>{};
  int attachFailures = 0;
  List<CombinedStaff> people = const [
    CombinedStaff(id: 1, name: 'Анна Партнёр', position: 'Partner'),
    CombinedStaff(
      id: 2,
      name: 'Борис Юрист',
      initials: 'BYU',
      position: 'Associate',
    ),
  ];

  void _load() {
    if (loadError case final error?) throw error;
  }

  Future<void> _act(String action, String id, [Object? value]) async {
    calls.add(value == null ? (action, id) : (action, id, value));
    if (actionError case final error?) throw error;
    if (onAction case final change?) {
      invoices = [for (final i in invoices) i.id == id ? change(i, action) : i];
    }
  }

  @override
  Future<TtInvoicePage> listDrafts(
    TtInvoiceFilters filters, {
    int limit = 50,
    int offset = 0,
  }) async {
    listed.add((filters: filters, offset: offset));
    _load();
    final drafts = [
      for (final i in invoices)
        if (i.status == TtInvoiceStatus.draft) i,
    ];
    return TtInvoicePage(
      items: drafts.skip(offset).take(limit).toList(),
      total: total ?? drafts.length,
      blocked: blocked,
    );
  }

  @override
  Future<TtInvoiceDirectory> loadDirectory() async {
    _load();
    return directory;
  }

  @override
  Future<TtInvoice> getInvoice(String id) async {
    _load();
    return invoices.firstWhere((i) => i.id == id);
  }

  @override
  Future<TtInvoice> create(TtInvoiceDraft draft) async {
    if (actionError case final error?) throw error;
    drafts.add(draft);
    final created = sampleInvoice(id: 'created', number: draft.number);
    invoices = [...invoices, created];
    return created;
  }

  @override
  Future<TtInvoice> createCombined(CombinedDraft draft) async {
    if (actionError case final error?) throw error;
    if (brokenClients.contains(draft.clientId)) {
      throw const ServerException('Клиент закрыт');
    }
    combined.add(draft);
    return sampleInvoice(id: 'c${combined.length}', number: draft.number);
  }

  @override
  Future<void> saveCombinedReport(String id, CombinedReport report) async {
    if (attachFailures > 0) {
      attachFailures--;
      throw const ServerException('Сервер занят');
    }
    attached[id] = report;
  }

  @override
  Future<List<CombinedStaff>> staff() async => people;

  Map<String, String> dates = const {};
  Object? datesError;

  @override
  Future<Map<String, String>> expenseDates(String projectId) async {
    if (datesError case final problem?) throw problem;
    return dates;
  }

  @override
  Future<void> edit(String id, TtInvoiceEdit edit) async {
    edits.add(edit);
    await _act('edit', id);
  }

  @override
  Future<void> saveNote(String id, String note, {required bool internal}) =>
      _act(internal ? 'internalNote' : 'partnerNote', id, note);

  @override
  Future<void> markSent(String id) => _act('sent', id);

  @override
  Future<void> unsend(String id) => _act('unsend', id);

  @override
  Future<void> markViewed(String id) => _act('viewed', id);

  @override
  Future<void> cancel(String id) => _act('cancel', id);

  @override
  Future<void> restore(String id) => _act('restore', id);

  @override
  Future<void> delete(String id) async {
    await _act('delete', id);
    invoices = [...invoices]..removeWhere((i) => i.id == id);
  }

  @override
  Future<void> pay(String id, TtPaymentInput payment) async {
    payments.add(payment);
    await _act('pay', id);
  }

  @override
  Future<void> savePaymentDocument(String id, String document) =>
      _act('document', id, document);

  @override
  Future<void> setRegistryStatus(String id, String label) =>
      _act('status', id, label);

  @override
  Future<void> saveCommission(String id, double? amount) =>
      _act('commission', id, amount);

  double? stalePdf;

  @override
  Future<TtInvoice> saveAmount(String id, double amount) async {
    await _act('amount', id, amount);
    return TtInvoice(id: id, clientId: 'c1', total: amount, pdfTotal: stalePdf);
  }

  @override
  Future<TtInvoicePdf?> currentPdf(String id) async => pdf;

  @override
  Future<TtReportFile> downloadPdf(String id, String fileName) async {
    await _act('download', id);
    return TtReportFile(name: fileName, bytes: const [1, 2]);
  }

  @override
  Future<void> replacePdf(String id, TtLocalPdf file) async {
    await _act('replacePdf', id, file.name);
    pdf = TtInvoicePdf(id: 'f2', fileName: file.name);
  }

  @override
  Future<List<TtUnbilledTime>> unbilledTime(
    String projectId,
    String from,
    String to,
  ) async {
    calls.add(('time', projectId, from, to));
    _load();
    if (brokenProjects.contains(projectId)) {
      throw const ServerException('Проект недоступен');
    }
    return timeOf[projectId] ?? time;
  }

  @override
  Future<List<TtUnbilledExpense>> unbilledExpenses(
    String projectId,
    String from,
    String to,
  ) async => expensesOf[projectId] ?? expenses;

  @override
  Future<List<TtBlockingExpense>> blockingExpenses(String projectId) async =>
      blocking;

  @override
  Future<Set<String>> confirmedEntryIds(String snapshotId) async {
    if (signedError case final error?) throw error;
    return signedIds;
  }

  @override
  Future<void> ensureRates(Set<String> dates, String currency) async =>
      calls.add(('rates', currency, (dates.toList()..sort()).join(' ')));

  @override
  Future<void> setSkipsConfirmation(TtInvoiceProject project, bool value) =>
      _act('skip', project.id, value);

  @override
  Future<List<TtCurrencyStats>> registryStatistics() async {
    _load();
    return stats;
  }
}
