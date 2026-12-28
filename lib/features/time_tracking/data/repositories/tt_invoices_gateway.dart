import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';
import 'tt_invoice_document_codec.dart';
import 'tt_invoices_parser.dart';
import 'tt_reports_parser.dart';

class TtInvoicesGateway implements TtInvoicesRepository {
  const TtInvoicesGateway(this._api, {DateTime Function()? now}) : _now = now;

  final ApiClient _api;
  final DateTime Function()? _now;

  static const _root = '/api/v1/time-tracking';
  static const _base = '$_root/invoices';
  static const _expensesPage = 200;

  static String _invoice(String id, [String action = '']) =>
      '$_base/${Uri.encodeComponent(id)}${action.isEmpty ? '' : '/$action'}';

  @override
  Future<TtInvoicePage> listDrafts(
    TtInvoiceFilters filters, {
    int limit = 50,
    int offset = 0,
  }) async {
    final TtInvoiceFilters(:clientId, :projectId, :dateFrom, :dateTo) = filters;
    final signed =
        projectId.isNotEmpty && dateFrom.isNotEmpty && dateTo.isNotEmpty;
    final response = await _api.get(
      _base,
      queryParameters: {
        'status': 'draft',
        'limit': '$limit',
        'offset': '$offset',
        'includeTotalCount': 'true',
        if (clientId.isNotEmpty) 'clientId': clientId,
        if (projectId.isNotEmpty) 'projectId': projectId,
        if (dateFrom.isNotEmpty) 'dateFrom': dateFrom,
        if (dateTo.isNotEmpty) 'dateTo': dateTo,
        if (signed) ...{
          'partnerBillingProjectId': projectId,
          'partnerBillingPeriodFrom': dateFrom,
          'partnerBillingPeriodTo': dateTo,
        },
      },
    );
    return parseTtInvoicePage(response.body);
  }

  @override
  Future<TtInvoiceDirectory> loadDirectory() async {
    final (clients, projects) = await ttBoth(
      _api.get(
        '$_root/clients',
        queryParameters: const {'includeArchived': 'true'},
      ),
      _api.get(
        '$_root/projects',
        queryParameters: const {
          'includeArchived': 'true',
          'includeBudgetMetrics': 'false',
        },
      ),
    );
    final today = ttIsoDate((_now ?? DateTime.now)());
    return TtInvoiceDirectory(
      clients: parseTtInvoiceClients(clients.body),
      projects: parseTtInvoiceProjects(projects.body, today),
    );
  }

  @override
  Future<TtInvoice> getInvoice(String id) async {
    final response = await _api.get(
      _invoice(id),
      queryParameters: const {'includePayments': 'true'},
    );
    return parseTtInvoice(response.body);
  }

  @override
  Future<TtInvoice> create(TtInvoiceDraft draft) async {
    final closing = draft.timeIds.isNotEmpty || draft.expenseIds.isNotEmpty;
    final services = draft.services;
    final response = await _api.send(
      'POST',
      _base,
      body: {
        'clientId': draft.clientId,
        'projectId': draft.projectId,
        'issueDate': draft.issueDate,
        'dueDate': draft.dueDate,
        if (draft.number.isNotEmpty) 'invoiceNumber': draft.number,
        if (draft.currency.isNotEmpty) 'currency': draft.currency,
        if (closing) ...{
          'timeEntryIds': draft.timeIds,
          'expenseIds': draft.expenseIds,
        },
        if (draft.periodFrom.isNotEmpty && draft.periodTo.isNotEmpty) ...{
          'partnerBillingPeriodFrom': draft.periodFrom,
          'partnerBillingPeriodTo': draft.periodTo,
        },
        if (draft.skipConfirmation) ...{
          'skipPartnerInvoiceConfirmation': true,
          'deferPartnerConfirmation': true,
        },
        if (draft.extraFee case final fee?) ...{
          'extraFixedFeeAmount': fee,
          'extraFixedFeeDescription': draft.extraFeeDescription,
        },
        if (services.isNotEmpty) ...{
          'billedAmount': ttRoundMoney(
            services.fold(0, (sum, line) => sum + line.amount),
          ),
          'serviceDescription': services.first.description,
          'billedServiceLines': [
            for (final line in services)
              {'description': line.description, 'amount': line.amount},
          ],
          'taxPercent': 0,
          'tax2Percent': 0,
          'discountPercent': 0,
        },
      },
    );
    return parseTtInvoice(response.body);
  }

  @override
  Future<TtInvoice> createCombined(CombinedDraft draft) async {
    final response = await _api.send(
      'POST',
      _base,
      body: {
        'clientId': draft.clientId,
        'issueDate': draft.issueDate,
        'dueDate': draft.dueDate,
        'invoiceNumber': _textOrNull(draft.number),
        'currency': draft.currency,
        if (draft.main) ...{
          'skipPartnerInvoiceConfirmation': true,
          'deferPartnerConfirmation': true,
          'partnerBillingPeriodFrom': draft.periodFrom,
          'partnerBillingPeriodTo': draft.periodTo,
          'timeEntryIds': draft.timeIds,
          'expenseIds': draft.expenseIds,
          'billedIncludesExpenses': true,
        },
        'billedAmount': draft.amount,
        'serviceDescription': draft.serviceDescription,
        'clientNote': draft.clientNote,
        'internalNote': draft.internalNote,
        'taxPercent': 0,
        'tax2Percent': 0,
        'discountPercent': 0,
      },
      timeout: const Duration(seconds: 90),
    );
    return parseTtInvoice(response.body);
  }

  @override
  Future<void> saveCombinedReport(String id, CombinedReport report) =>
      _api.patch(
        _invoice(id),
        body: {
          'documentOverrides': {
            'v': 1,
            'reportLayout': 'combined',
            'combinedReport': combinedReportJson(report),
          },
        },
      );

  @override
  Future<List<CombinedStaff>> staff() async {
    final (users, initials) = await ttBoth(
      _api.get('$_root/users'),
      _storedInitials(),
    );
    return parseCombinedStaff(users.body, initials);
  }

  Future<Map<int, String>> _storedInitials() async {
    try {
      final response = await _api.get('$_root/reports/users-for-filter');
      return {
        for (final user in parseTtReportFilterUsers(response.body))
          user.id: user.initials,
      };
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<void> edit(String id, TtInvoiceEdit edit) async {
    final note = edit.extraFeeDescription.trim();
    await _api.patch(
      _invoice(id),
      body: {
        'issueDate': edit.issueDate,
        'dueDate': edit.dueDate,
        'taxPercent': edit.taxPercent,
        'tax2Percent': edit.tax2Percent,
        'discountPercent': edit.discountPercent,
        'clientNote': _textOrNull(edit.clientNote),
        'internalNote': _textOrNull(edit.internalNote),
        'extraFixedFeeAmount': edit.extraFee,
        'extraFixedFeeDescription': edit.extraFee > 0 && note.isNotEmpty
            ? note
            : null,
      },
    );
  }

  static String? _textOrNull(String text) => text.trim().isEmpty ? null : text;

  @override
  Future<void> saveNote(
    String id,
    String note, {
    required bool internal,
  }) async {
    await _api.patch(
      _invoice(id),
      body: {internal ? 'internalNote' : 'clientNote': _textOrNull(note)},
    );
  }

  @override
  Future<void> markSent(String id) => _api.send('POST', _invoice(id, 'send'));

  @override
  Future<void> unsend(String id) => _api.post(_invoice(id, 'unsend'));

  @override
  Future<void> markViewed(String id) => _api.post(_invoice(id, 'mark-viewed'));

  @override
  Future<void> cancel(String id) => _api.post(_invoice(id, 'cancel'));

  @override
  Future<void> restore(String id) => _api.post(_invoice(id, 'restore'));

  @override
  Future<void> delete(String id) => _api.delete(_invoice(id));

  @override
  Future<void> pay(String id, TtPaymentInput payment) => _api.post(
    _invoice(id, 'payments'),
    body: {
      if (payment.amount case final amount?)
        'amount': amount.toStringAsFixed(2),
      if (payment.paidAt case final at?) 'paidAt': at.toUtc().toIso8601String(),
      if (payment.method.isNotEmpty) 'paymentMethod': payment.method,
      if (payment.note.isNotEmpty) 'note': payment.note,
    },
  );

  @override
  Future<void> savePaymentDocument(String id, String document) => _api.post(
    _invoice(id, 'payment-confirmation'),
    body: {'documentUrl': document},
  );

  @override
  Future<void> setRegistryStatus(String id, String label) =>
      _api.post(_invoice(id, 'registry-status'), body: {'status': label});

  @override
  Future<void> saveCommission(String id, double? amount) => _api.put(
    _invoice(id, 'bank-commission'),
    body: {'amount': amount == null ? '' : amount.toStringAsFixed(2)},
  );

  @override
  Future<TtInvoice> saveAmount(String id, double amount) async =>
      parseTtInvoice(
        (await _api.put(
          _invoice(id, 'amount'),
          body: {'amount': amount.toStringAsFixed(2)},
        )).body,
      );

  @override
  Future<TtInvoicePdf?> currentPdf(String id) async =>
      parseTtInvoicePdf((await _api.get(_invoice(id, 'pdf-file'))).body);

  @override
  Future<TtReportFile> downloadPdf(String id, String fileName) async {
    final response = await _api.getBinary(_invoice(id, 'pdf-file/content'));
    if (response.bodyBytes.isEmpty) {
      throw const ServerException('Сервер вернул пустой файл');
    }
    return TtReportFile(name: fileName, bytes: response.bodyBytes);
  }

  @override
  Future<void> replacePdf(String id, TtLocalPdf file) => _api.multipart(
    'PUT',
    _invoice(id, 'pdf-file'),
    fields: const {},
    fileField: 'file',
    filePath: file.path,
    fileName: file.name,
    timeout: const Duration(seconds: 120),
  );

  static Map<String, String> _period(String project, String from, String to) =>
      {'projectId': project, 'dateFrom': from, 'dateTo': to};

  @override
  Future<List<TtUnbilledTime>> unbilledTime(
    String projectId,
    String from,
    String to,
  ) async {
    final response = await _api.get(
      '$_base/unbilled-time',
      queryParameters: _period(projectId, from, to),
      timeout: const Duration(seconds: 45),
    );
    return parseTtUnbilledTime(response.body);
  }

  @override
  Future<List<TtUnbilledExpense>> unbilledExpenses(
    String projectId,
    String from,
    String to,
  ) async {
    final response = await _api.get(
      '$_base/unbilled-expenses',
      queryParameters: _period(projectId, from, to),
      timeout: const Duration(seconds: 45),
    );
    return parseTtUnbilledExpenses(response.body);
  }

  @override
  Future<List<TtBlockingExpense>> blockingExpenses(String projectId) async {
    final found = <TtBlockingExpense>[];
    for (var skip = 0; ; skip += _expensesPage) {
      final response = await _api.get(
        '/api/v1/expenses',
        queryParameters: {
          'projectId': projectId,
          'isReimbursable': 'true',
          'scopeMode': 'company',
          'sortBy': 'expenseDate',
          'sortOrder': 'desc',
          'limit': '$_expensesPage',
          'skip': '$skip',
        },
      );
      final page = parseTtBlockingExpenses(response.body, projectId);
      found.addAll(page.blocking);
      final seen = skip + page.count;
      if (page.count < _expensesPage || seen >= (page.total ?? seen + 1)) {
        return found;
      }
    }
  }

  @override
  Future<Map<String, String>> expenseDates(String projectId) async {
    final found = <String, String>{};
    for (var skip = 0; ; skip += _expensesPage) {
      final response = await _api.get(
        '/api/v1/expenses',
        queryParameters: {
          'projectId': projectId,
          'limit': '$_expensesPage',
          'skip': '$skip',
        },
      );
      final page = parseTtExpenseDates(response.body);
      found.addAll(page.dates);
      final seen = skip + page.count;
      if (page.count < _expensesPage || seen >= (page.total ?? seen + 1)) {
        return found;
      }
    }
  }

  @override
  Future<Set<String>> confirmedEntryIds(String snapshotId) async {
    final response = await _api.get(
      '$_root/reports/snapshots/${Uri.encodeComponent(snapshotId)}',
      timeout: const Duration(seconds: 45),
    );
    return parseTtSnapshotEntryIds(response.body);
  }

  @override
  Future<void> ensureRates(Set<String> dates, String currency) => _api.send(
    'POST',
    '$_base/fx-rates/ensure',
    body: {
      'dates': dates.toList(),
      if (currency.isNotEmpty) 'currency': currency,
    },
  );

  @override
  Future<void> setSkipsConfirmation(TtInvoiceProject project, bool value) =>
      _api.patch(
        '$_root/clients/${Uri.encodeComponent(project.clientId)}'
        '/projects/${Uri.encodeComponent(project.id)}',
        body: {'skipPartnerInvoiceConfirmation': value},
      );

  @override
  Future<List<TtCurrencyStats>> registryStatistics() async {
    final response = await _api.get(
      '$_root/invoice-registry/statistics',
      queryParameters: const {'year': '2026'},
    );
    return parseTtRegistryStatistics(response.body);
  }
}
