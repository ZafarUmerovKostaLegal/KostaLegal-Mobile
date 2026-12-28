import 'dart:convert';
import 'dart:math' as math;

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/tt_invoice_logic.dart';
import 'tt_invoice_document_codec.dart';

typedef _Json = Map<String, dynamic>;

_Json? _map(Object? raw) => raw is Map ? Map<String, dynamic>.from(raw) : null;

Object? _pick(_Json m, String a, [String? b]) =>
    m[a] ?? (b == null ? null : m[b]);

String _str(_Json m, String a, [String? b]) => '${_pick(m, a, b) ?? ''}'.trim();

double? _num(_Json m, String a, [String? b]) {
  final value = _pick(m, a, b);
  if (value is num) return value.toDouble();
  if (value is! String) return null;
  return double.tryParse(value.replaceAll(' ', '').replaceAll(',', '.'));
}

bool _flag(_Json m, String a, [String? b]) => _pick(m, a, b) == true;

String _date(String raw) => raw.length > 10 ? raw.substring(0, 10) : raw;

List<_Json> _list(Object? decoded, [String key = 'items']) {
  final raw = decoded is Map ? decoded[key] : decoded;
  return raw is List ? [for (final item in raw) ?_map(item)] : const [];
}

TtInvoicePage parseTtInvoicePage(String body) {
  final decoded = jsonDecode(body);
  final items = [for (final m in _list(decoded)) ?_invoice(m)];
  final map = _map(decoded) ?? const {};
  return TtInvoicePage(
    items: items,
    total: _num(map, 'totalCount', 'total_count')?.toInt() ?? items.length,
    blocked: _flag(map, 'partnerConfirmationBlocked'),
  );
}

TtInvoice parseTtInvoice(String body) =>
    _invoice(_map(jsonDecode(body)) ?? const {}) ??
    (throw const ServerException('Некорректный ответ сервера'));

TtInvoice? _invoice(_Json m) {
  final id = _str(m, 'id');
  if (id.isEmpty) return null;
  final payments = [for (final p in _list(m, 'payments')) _payment(p)];
  final total = _num(m, 'totalAmount', 'total_amount') ?? 0;
  final commission = _num(m, 'bankCommission', 'bank_commission') ?? 0;
  final paid = math.max<double>(
    _num(m, 'amountPaid', 'amount_paid') ?? 0,
    payments.fold(0, (sum, p) => sum + p.amount),
  );
  return TtInvoice(
    id: id,
    clientId: _str(m, 'clientId', 'client_id'),
    projectId: _str(m, 'projectId', 'project_id'),
    number: _str(m, 'invoiceNumber', 'invoice_number'),
    issueDate: _date(_str(m, 'issueDate', 'issue_date')),
    dueDate: _date(_str(m, 'dueDate', 'due_date')),
    currency: _str(m, 'currency').toUpperCase(),
    status: TtInvoiceStatus.parse(_str(m, 'status')),
    subtotal: _num(m, 'subtotal') ?? 0,
    discountPercent: _num(m, 'discountPercent', 'discount_percent') ?? 0,
    taxPercent: _num(m, 'taxPercent', 'tax_percent') ?? 0,
    tax2Percent: _num(m, 'tax2Percent', 'tax2_percent') ?? 0,
    discountAmount: _num(m, 'discountAmount', 'discount_amount') ?? 0,
    taxAmount: _num(m, 'taxAmount', 'tax_amount') ?? 0,
    total: total,
    paid: ttRoundMoney(paid),
    balance: ttRoundMoney(math.max<double>(0, total - paid - commission)),
    commission: commission,
    pdfTotal: _num(m, 'pdfTotalAmount'),
    clientNote: _str(m, 'clientNote', 'client_note'),
    internalNote: _str(m, 'internalNote', 'internal_note'),
    createdAt: _str(m, 'createdAt', 'created_at'),
    lines: [for (final l in _list(m, 'lines')) _line(l)],
    payments: payments,
    needsPaymentDocument: _flag(m, 'requiresPaymentConfirmationDocument'),
    paymentDocument: _str(m, 'paymentConfirmationDocumentUrl'),
    paymentDocumentAt: _str(m, 'paymentConfirmationRecordedAt'),
    periodFrom: _date(_str(m, 'partnerBillingPeriodFrom')),
    periodTo: _date(_str(m, 'partnerBillingPeriodTo')),
    document: parseInvoiceDocument(
      _pick(m, 'documentOverrides', 'document_overrides'),
    ),
  );
}

TtInvoiceLine _line(_Json m) => TtInvoiceLine(
  id: _str(m, 'id'),
  kind: TtInvoiceLineKind.parse(_str(m, 'lineKind', 'line_kind')),
  description: _str(m, 'description'),
  quantity: _num(m, 'quantity') ?? 0,
  unitAmount: _num(m, 'unitAmount', 'unit_amount') ?? 0,
  total: _num(m, 'lineTotal', 'line_total') ?? 0,
  workDate: _date(_str(m, 'timeEntryWorkDate', 'time_entry_work_date')),
  sourceCurrency: _str(m, 'sourceCurrency', 'source_currency').toUpperCase(),
  sourceAmount: _num(m, 'sourceAmount', 'source_amount'),
  authorId:
      _num(m, 'timeAuthorAuthUserId', 'time_author_auth_user_id')?.toInt() ?? 0,
  taskName: _str(m, 'timeEntryTaskName', 'time_entry_task_name'),
  expenseId: _str(m, 'expenseRequestId', 'expense_request_id'),
);

TtInvoicePayment _payment(_Json m) => TtInvoicePayment(
  id: _str(m, 'id'),
  amount: _num(m, 'amount') ?? 0,
  method: _str(m, 'paymentMethod', 'payment_method'),
  note: _str(m, 'note'),
  paidAt: _str(m, 'paidAt', 'paid_at'),
);

List<TtInvoiceClient> parseTtInvoiceClients(String body) => [
  for (final m in _list(jsonDecode(body)))
    if (_str(m, 'id').isNotEmpty)
      TtInvoiceClient(
        id: _str(m, 'id'),
        name: _str(m, 'name'),
        currency: _str(m, 'currency').toUpperCase(),
        archived: _flag(m, 'isArchived', 'is_archived'),
      ),
]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

List<TtInvoiceProject> parseTtInvoiceProjects(String body, String today) => [
  for (final m in _list(jsonDecode(body)))
    if (_str(m, 'id').isNotEmpty) _project(m, today),
]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

TtInvoiceProject _project(_Json m, String today) {
  final status = _str(m, 'status').toLowerCase();
  final end = _date(_str(m, 'endDate', 'end_date'));
  final fee = _num(m, 'extraFixedFeeAmount', 'extra_fixed_fee_amount') ?? 0;
  return TtInvoiceProject(
    id: _str(m, 'id'),
    clientId: _str(m, 'clientId', 'client_id'),
    name: _str(m, 'name'),
    code: _str(m, 'code'),
    currency: _str(m, 'currency').toUpperCase(),
    closed:
        status == 'archived' ||
        status == 'paused' ||
        _flag(m, 'isArchived', 'is_archived') ||
        _flag(m, 'isPaused', 'is_paused') ||
        (end.isNotEmpty && end.compareTo(today) < 0),
    skipsConfirmation: _flag(
      m,
      'skipPartnerInvoiceConfirmation',
      'skip_partner_invoice_confirmation',
    ),
    extraFee: fee > 0 ? ttRoundMoney(fee) : 0,
    extraFeeDescription: _str(
      m,
      'extraFixedFeeDescription',
      'extra_fixed_fee_description',
    ),
  );
}

List<TtUnbilledTime> parseTtUnbilledTime(String body) => [
  for (final m in _list(jsonDecode(body)))
    if (_str(m, 'id').isNotEmpty)
      TtUnbilledTime(
        id: _str(m, 'id'),
        workDate: _date(_str(m, 'workDate', 'work_date')),
        hours: _num(m, 'hours') ?? 0,
        amount: _num(m, 'billableAmount', 'billable_amount') ?? 0,
        currency: _str(m, 'currency').toUpperCase(),
        description: _str(m, 'description'),
        taskName: _str(m, 'taskName', 'task_name'),
        packageCovered: _flag(m, 'packageCovered', 'package_covered'),
        userId: _num(m, 'authUserId', 'auth_user_id')?.toInt() ?? 0,
        billableHours: _num(m, 'billableHours', 'billable_hours'),
        flatFee: _flag(m, 'flatFee', 'flat_fee'),
      ),
];

List<TtUnbilledExpense> parseTtUnbilledExpenses(String body) => [
  for (final m in _list(jsonDecode(body)))
    if (_str(m, 'id').isNotEmpty)
      TtUnbilledExpense(
        id: _str(m, 'id'),
        date: _date(_str(m, 'expenseDate', 'expense_date')),
        amountUsd: _num(m, 'equivalentAmount', 'equivalent_amount') ?? 0,
        amountUzs: _num(m, 'amountUzs', 'amount_uzs') ?? 0,
        description: _str(m, 'description'),
      ),
];

({List<TtBlockingExpense> blocking, int count, int? total})
parseTtBlockingExpenses(String body, String projectId) {
  final decoded = jsonDecode(body);
  final rows = _list(decoded);
  final own = {'', projectId.toLowerCase()};
  return (
    count: rows.length,
    total: _num(_map(decoded) ?? const {}, 'total')?.toInt(),
    blocking: [
      for (final m in rows)
        if (own.contains(_str(m, 'projectId', 'project_id').toLowerCase()) &&
            ttExpenseBlocksInvoice(
              status: _str(m, 'status'),
              type: _str(m, 'expenseType', 'expense_type'),
              reimbursable: _flag(m, 'isReimbursable', 'is_reimbursable'),
            ))
          TtBlockingExpense(
            id: _str(m, 'id'),
            status: _str(m, 'status'),
            date: _date(_str(m, 'expenseDate', 'expense_date')),
            description: _str(m, 'description'),
            amountUzs: _num(m, 'amountUzs', 'amount_uzs') ?? 0,
          ),
    ],
  );
}

const _hourKeys = [
  'billableHours',
  'billable_hours',
  'hours',
  'durationHours',
  'duration_hours',
  'totalHours',
  'total_hours',
  'quantity',
];

Set<String> parseTtSnapshotEntryIds(String body) {
  final ids = <String>{};
  for (final row in _list(jsonDecode(body), 'rows')) {
    final effective = _map(row['effective']) ?? const {};
    final data = effective.isEmpty
        ? _map(row['data']) ?? const <String, dynamic>{}
        : effective;
    final source = _str(row, 'sourceType', 'source_type').toLowerCase();
    if (_flag(data, 'isVoided', 'is_voided') ||
        _str(data, 'rowKind', 'row_kind').toLowerCase() == 'aggregate' ||
        RegExp('aggregate|rollup|summary').hasMatch(source)) {
      continue;
    }
    double? hours;
    for (final key in _hourKeys) {
      hours ??= _num(data, key);
    }
    if ((hours ?? 0) <= 1e-9) continue;
    var id = _str(data, 'timeEntryId', 'time_entry_id');
    if (id.isEmpty && RegExp('time|entry').hasMatch(source)) {
      id = _str(row, 'sourceId', 'source_id');
    }
    if (id.isNotEmpty) ids.add(id);
  }
  return ids;
}

List<CombinedStaff> parseCombinedStaff(
  String body,
  Map<int, String> initials,
) => [
  for (final m in _list(jsonDecode(body)))
    if ((_num(m, 'id') ?? _num(m, 'authUserId', 'auth_user_id'))?.toInt()
        case final id? when id > 0)
      CombinedStaff(
        id: id,
        name: _str(m, 'displayName', 'display_name'),
        email: _str(m, 'email'),
        initials: switch (initials[id]) {
          final own? when own.isNotEmpty => own,
          _ => _str(m, 'initials'),
        },
        position: _str(m, 'position'),
      ),
];

({int count, int? total, Map<String, String> dates}) parseTtExpenseDates(
  String body,
) {
  final decoded = jsonDecode(body);
  final rows = _list(decoded);
  return (
    count: rows.length,
    total: _num(_map(decoded) ?? const {}, 'total')?.toInt(),
    dates: {
      for (final m in rows)
        _str(m, 'id'): _date(_str(m, 'expenseDate', 'expense_date')),
    },
  );
}

TtInvoicePdf? parseTtInvoicePdf(String body) {
  final current = _map((_map(jsonDecode(body)) ?? const {})['current']);
  if (current == null) return null;
  return TtInvoicePdf(
    id: _str(current, 'id'),
    fileName: _str(current, 'fileName', 'file_name'),
    sizeBytes: _num(current, 'sizeBytes', 'size_bytes')?.toInt() ?? 0,
    uploadedAt: _str(current, 'uploadedAt', 'uploaded_at'),
  );
}

List<TtCurrencyStats> parseTtRegistryStatistics(String body) {
  final map = _map(jsonDecode(body)) ?? const {};
  final partners = _list(_map(map['partnerMatrix']), 'partners');
  return ttSortStats([
    for (final row in _list(map, 'invoicedByCurrency'))
      if (_str(row, 'currency') case final currency when currency.isNotEmpty)
        TtCurrencyStats(
          currency: currency,
          invoiced: _num(row, 'invoiced') ?? 0,
          partners: [
            for (final p in partners)
              if (_num(_map(p['amounts']) ?? const {}, currency)
                  case final amount? when amount > 0)
                TtPartnerAmount(_str(p, 'partner'), amount),
          ],
        ),
  ]);
}
