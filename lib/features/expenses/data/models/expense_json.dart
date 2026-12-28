import 'dart:convert';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../../domain/expense_report.dart';

List<Expense> decodeExpenseList(String body) {
  const message = 'Некорректный список расходов';
  final decoded = _decode(body, message);
  final List<dynamic> list;
  if (decoded is List) {
    list = decoded;
  } else if (decoded is Map) {
    final items = decoded['items'] ?? decoded['data'] ?? decoded['results'];
    list = items is List ? items : const [];
  } else {
    throw const ServerException(message);
  }
  return list
      .whereType<Map>()
      .map((item) => parseExpense(Map<String, dynamic>.from(item)))
      .where((expense) => expense.id.isNotEmpty)
      .toList();
}

ExpensesListResult decodeExpenseListResult(String body) {
  final items = decodeExpenseList(body);
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    decoded = null;
  }
  if (decoded is! Map) return ExpensesListResult(items: items);
  final map = Map<String, dynamic>.from(decoded);
  return ExpensesListResult(
    items: items,
    total: _int(map, const ['total', 'count']),
    totalAmountUzs: _numOrNull(map, const [
      'totalAmountUzs',
      'total_amount_uzs',
    ]),
  );
}

CashLedger decodeCashLedger(String body) {
  const message = 'Некорректный ответ кассы';
  final decoded = _decode(body, message);
  if (decoded is! Map) throw const ServerException(message);
  final map = Map<String, dynamic>.from(decoded);
  final history = map['history'] is List ? map['history'] as List : const [];
  return CashLedger(
    balance: _numOrNull(map, const ['balance']),
    balanceSet: map['balanceSet'] == true || map['balance_set'] == true,
    history: [
      for (final raw in history.whereType<Map>())
        _cashMovement(Map<String, dynamic>.from(raw)),
    ],
  );
}

CashMovement _cashMovement(Map<String, dynamic> json) => CashMovement(
  id: _int(json, const ['id']) ?? 0,
  kind: CashKind.fromApi(_str(json, const ['kind'])),
  amount: _numOrNull(json, const ['amount']) ?? 0,
  balanceAfter: _numOrNull(json, const ['balanceAfter', 'balance_after']) ?? 0,
  note: _str(json, const ['note']) ?? '',
  text: _str(json, const ['text']) ?? '',
  createdAt: _date(json, const ['createdAt', 'created_at']),
  expenseId: _str(json, const ['expenseId', 'expense_id']),
);

Expense decodeExpense(String body) {
  const message = 'Некорректный ответ расхода';
  final decoded = _decode(body, message);
  if (decoded is! Map) throw const ServerException(message);
  final map = Map<String, dynamic>.from(decoded);
  final inner = map['item'] ?? map['data'] ?? map['expense'];
  return parseExpense(
    inner is Map && map['id'] == null && map['uuid'] == null
        ? Map<String, dynamic>.from(inner)
        : map,
  );
}

Object? _decode(String body, String message) {
  try {
    return jsonDecode(body);
  } on FormatException {
    throw ServerException(message);
  }
}

Expense parseExpense(Map<String, dynamic> json) {
  final createdBy = _asMap(json['createdBy']) ?? _asMap(json['created_by']);
  final partner =
      _asMap(json['partnerUser']) ?? _asMap(json['partner_user']) ?? const {};
  final project = _asMap(json['project']);
  final author =
      _str(createdBy ?? const {}, const [
        'displayName',
        'display_name',
        'name',
        'fullName',
        'full_name',
        'email',
      ]) ??
      _str(json, const ['authorName', 'author_name']);
  final projectName =
      _str(json, const ['projectName', 'project_name']) ??
      _str(project ?? const {}, const ['name']);

  return Expense(
    id: _str(json, const ['id', 'uuid']) ?? '',
    amount: _numOrNull(json, const ['amountUzs', 'amount_uzs', 'amount']) ?? 0,
    currency:
        _str(json, const ['currency', 'amountCurrency', 'amount_currency']) ??
        'UZS',
    status: ExpenseStatus.fromApi(_str(json, const ['status'])),
    description: _str(json, const ['description']) ?? '',
    projectName: projectName,
    projectId: _str(json, const ['projectId', 'project_id']),
    date: _date(json, const ['expenseDate', 'expense_date', 'date']),
    authorName: author,
    createdByUserId:
        _int(json, const ['createdByUserId', 'created_by_user_id']) ??
        _int(createdBy ?? const {}, const ['id']) ??
        0,
    expenseType: _str(json, const ['expenseType', 'expense_type']),
    expenseSubtype: _str(json, const ['expenseSubtype', 'expense_subtype']),
    paymentMethod: _str(json, const ['paymentMethod', 'payment_method']),
    isReimbursable:
        json['isReimbursable'] == true ||
        json['is_reimbursable'] == true ||
        json['isReimbursable'] == 'true',
    vendor: _str(json, const ['vendor']),
    comment: _str(json, const ['comment']),
    rejectionReason: _str(json, const ['rejectionReason', 'rejection_reason']),
    equivalentAmount: _numOrNull(json, const [
      'equivalentAmount',
      'equivalent_amount',
    ]),
    exchangeRate: _numOrNull(json, const ['exchangeRate', 'exchange_rate']),
    attachmentsCount:
        _int(json, const ['attachmentsCount', 'attachments_count']) ??
        (json['attachments'] is List
            ? (json['attachments'] as List).length
            : 0),
    expenseCategoryId: _str(json, const [
      'expenseCategoryId',
      'expense_category_id',
    ]),
    authorEmail: _str(createdBy ?? const {}, _emailKeys),
    partnerName: _str(partner, const [
      'displayName',
      'display_name',
      'name',
      'fullName',
      'full_name',
    ]),
    partnerEmail: _str(partner, _emailKeys),
    partnerUserId:
        _int(json, const ['partnerUserId', 'partner_user_id']) ??
        _int(partner, const ['id']),
    businessPurpose: _str(json, const ['businessPurpose', 'business_purpose']),
    createdAt: _date(json, const ['createdAt', 'created_at']),
    reimbursementCardNumber: _str(json, const [
      'reimbursementCardNumber',
      'reimbursement_card_number',
    ]),
    attachments: [
      for (final row in _rows(json['attachments']))
        if (_str(row, const ['id']) case final id?)
          ExpenseAttachment(
            id: id,
            name: _str(row, const ['fileName', 'file_name']) ?? 'Файл',
            size: _int(row, const ['sizeBytes', 'size_bytes']) ?? 0,
            kind: ExpenseFileKind.fromApi(
              _str(row, const ['attachmentKind', 'attachment_kind']),
            ),
            uploadedAt: _date(row, const ['uploadedAt', 'uploaded_at']),
          ),
    ],
    history: [
      for (final row in _rows(json['statusHistory'] ?? json['status_history']))
        ExpenseStatusChange(
          status: ExpenseStatus.fromApi(
            _str(row, const ['toStatus', 'to_status']),
          ),
          userId:
              _int(row, const ['changedByUserId', 'changed_by_user_id']) ?? 0,
          comment: _str(row, const ['comment']),
          at: _date(row, const ['changedAt', 'changed_at']),
        ),
    ],
    approvedBy: _person(json['approvedBy'] ?? json['approved_by']),
    approvedAt: _date(json, const ['approvedAt', 'approved_at']),
    paidBy: _person(json['paidBy'] ?? json['paid_by']),
    paidAt: _date(json, const ['paidAt', 'paid_at']),
  );
}

Iterable<Map<String, dynamic>> _rows(Object? value) => value is List
    ? value.whereType<Map>().map(Map<String, dynamic>.from)
    : const [];

Iterable<Map<String, dynamic>> _items(String body, String message) {
  final decoded = _decode(body, message);
  return _rows(decoded is Map ? decoded['items'] : decoded);
}

ExpensePerson? _person(Object? raw) {
  final json = _asMap(raw);
  final id = json == null ? null : _int(json, const ['id']);
  if (json == null || id == null || id <= 0) return null;
  final email = _str(json, _emailKeys);
  return ExpensePerson(
    id: id,
    name:
        _str(json, const ['displayName', 'display_name', 'name']) ??
        email ??
        'Пользователь #$id',
    email: email,
  );
}

bool _inactive(Map<String, dynamic> row) => const [
  'is_blocked',
  'isBlocked',
  'is_archived',
  'isArchived',
].any((key) => row[key] == true);

List<ExpensePerson> decodeExpensePeople(
  String body, {
  bool activeOnly = false,
}) => [
  for (final row in _items(body, 'Некорректный список сотрудников'))
    if (!activeOnly || !_inactive(row)) ?_person(row),
]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

List<ExpenseProjectOption> decodeExpenseProjects(String body) =>
    [
      for (final row in _items(body, 'Некорректный список проектов'))
        if (row['isArchived'] != true && row['is_archived'] != true)
          if (_str(row, const ['id']) case final id?)
            ExpenseProjectOption(
              id: id,
              name: _str(row, const ['name']) ?? '',
              client:
                  _str(row, const ['clientName', 'client_name', 'client']) ??
                  '',
              code: _str(row, const ['code']),
            ),
    ]..sort((a, b) {
      final byClient = a.client.toLowerCase().compareTo(b.client.toLowerCase());
      return byClient != 0
          ? byClient
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

ApprovalRouting decodeApprovalRouting(String body) {
  final json = _asMap(_decode(body, 'Некорректный ответ настроек')) ?? const {};
  return ApprovalRouting(
    lowLimitUzs: json['lowTierEnabled'] == true
        ? _numOrNull(json, const ['lowLimitUzs'])
        : null,
  );
}

const _emailKeys = ['email', 'mail', 'userPrincipalName'];

List<ExpenseCategoryOption> decodeExpenseCategories(String body) {
  final decoded = _decode(body, 'Некорректный список категорий');
  final list = decoded is List
      ? decoded
      : decoded is Map && decoded['items'] is List
      ? decoded['items'] as List
      : const [];
  return [
    for (final raw in list.whereType<Map>())
      if (raw['isArchived'] != true && raw['is_archived'] != true)
        if (_str(Map<String, dynamic>.from(raw), const ['id']) case final id?)
          ExpenseCategoryOption(
            id: id,
            name: _str(Map<String, dynamic>.from(raw), const ['name']) ?? '—',
          ),
  ];
}

CbuRates decodeCbuRates(String body) {
  final decoded = _decode(body, 'Некорректный ответ курса ЦБ');
  final rows = decoded is List
      ? decoded
      : decoded is Map && decoded['rows'] is List
      ? decoded['rows'] as List
      : const [];
  final perUnit = <String, double>{};
  for (final raw in rows.whereType<Map>()) {
    final row = Map<String, dynamic>.from(raw);
    final ccy = (_str(row, const ['Ccy', 'ccy']) ?? '').toUpperCase();
    final rate = _numOrNull(row, const ['Rate', 'rate']);
    final nominal = _numOrNull(row, const ['Nominal', 'nominal']) ?? 1;
    if (ccy.isEmpty || rate == null || rate <= 0 || nominal <= 0) continue;
    perUnit[ccy] = rate / nominal;
  }
  final usd = perUnit['USD'];
  if (usd == null) {
    throw const ServerException('Курс ЦБ РУз недоступен. Повторите позже.');
  }
  return CbuRates(uzsPerUsd: usd, uzsPerUnit: perUnit);
}

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return null;
}

String? _str(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v == null) continue;
    if (v is Map) {
      final nested = _str(Map<String, dynamic>.from(v), const [
        'name',
        'displayName',
        'display_name',
      ]);
      if (nested != null) return nested;
      continue;
    }
    final s = v.toString().trim();
    if (s.isNotEmpty && s != 'null') return s;
  }
  return null;
}

int? _int(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v is int) return v;
    if (v is num && v.isFinite) return v.toInt();
    if (v is String) {
      final n = int.tryParse(v.trim());
      if (n != null) return n;
    }
  }
  return null;
}

double? _numOrNull(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final value = json[k];
    final raw = value is Map
        ? value[r'$numberDecimal'] ?? value['value']
        : value;
    if (raw is num && raw.isFinite) return raw.toDouble();
    if (raw is String) {
      final parsed = double.tryParse(
        raw
            .trim()
            .replaceAll('\u00a0', '')
            .replaceAll(' ', '')
            .replaceAll(',', '.'),
      );
      if (parsed != null && parsed.isFinite) return parsed;
    }
  }
  return null;
}

DateTime? _date(Map<String, dynamic> json, List<String> keys) {
  final raw = _str(json, keys);
  return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
}

ExpenseProjectLabels decodeExpenseProjectLabels(String body) {
  final decoded = _decode(body, 'Некорректный список проектов');
  final list = decoded is List
      ? decoded
      : decoded is Map && decoded['items'] is List
      ? decoded['items'] as List
      : const [];
  final labels = <String, ExpenseProjectLabel>{};
  for (final raw in list.whereType<Map>()) {
    final row = Map<String, dynamic>.from(raw);
    final id = _str(row, const ['id']);
    if (id == null) continue;
    labels[id] = ExpenseProjectLabel(
      project: _str(row, const ['name']) ?? '',
      client:
          _str(row, const ['clientName', 'client_name']) ??
          _str(_asMap(row['client']) ?? const {}, const ['name']) ??
          '',
    );
  }
  return labels;
}
