import '../../domain/entities/tt_report_entry.dart';
import '../../domain/tt_report_logic.dart';

List<TtReportEntry> parseTtReportEntries(
  Object? raw, {
  required Map<String, Object?> row,
  required Map<String, Object?> user,
  required int userId,
  required String userName,
  required String currency,
  bool aggregate = false,
}) => [
  if (raw is List)
    for (final (index, line) in raw.indexed)
      if (line is Map)
        _entry(
          Map<String, Object?>.from(line),
          row: row,
          user: user,
          userId: userId,
          userName: userName,
          currency: currency,
          index: index,
          aggregate: aggregate,
        ),
];

TtReportEntry _entry(
  Map<String, Object?> m, {
  required Map<String, Object?> row,
  required Map<String, Object?> user,
  required int userId,
  required String userName,
  required String currency,
  required int index,
  required bool aggregate,
}) {
  final hours = _num(m, const ['hours']) ?? 0;
  final userHours = _num(user, const ['total_hours', 'totalHours']) ?? 0;
  double share(List<String> keys) =>
      userHours > 0 ? hours * (_num(user, keys) ?? 0) / userHours : 0;
  final flag = switch (m['is_billable'] ?? m['isBillable'] ?? m['billable']) {
    final bool value => value,
    _ => null,
  };
  final billableHours =
      _num(m, const ['billable_hours', 'billableHours']) ??
      switch (flag) {
        true => hours,
        false => 0.0,
        null => share(const ['billable_hours', 'billableHours']),
      };
  final amount =
      _num(m, const [
        'amount_to_pay',
        'amountToPay',
        'billable_amount',
        'billableAmount',
      ]) ??
      share(const ['billable_amount', 'billableAmount']);
  final rate = _num(m, const ['billable_rate', 'billableRate']) ?? 0;
  final id = aggregate
      ? ''
      : _text(m, const ['id', 'time_entry_id', 'timeEntryId']);
  final task = _text(m, const ['task_name', 'taskName']);
  final date = _date(_text(m, const ['work_date', 'workDate']));
  final name = _text(m, const ['employee_name', 'employeeName']);
  final ownCurrency = _text(m, const [
    'billable_currency',
    'billableCurrency',
    'currency',
  ]).toUpperCase();
  String inherited(List<String> keys) {
    final value = _text(m, keys);
    return value.isNotEmpty ? value : _text(row, keys);
  }

  final projectId = inherited(const ['project_id', 'projectId']);
  return TtReportEntry(
    key: id.isNotEmpty ? id : '$userId-$projectId-$date-$index',
    id: id,
    authUserId:
        _num(m, const ['auth_user_id', 'authUserId'])?.toInt() ?? userId,
    employeeName: name.isEmpty ? userName : name,
    position: _text(m, const ['employee_position', 'employeePosition']),
    workDate: date,
    recordedAt: _text(m, const ['recorded_at', 'recordedAt']),
    hours: hours,
    billableHours: billableHours,
    amount: amount,
    rate: rate > 0 || billableHours <= 0 ? rate : amount / billableHours,
    currency: ownCurrency.isEmpty ? currency : ownCurrency,
    isBillable: flag ?? billableHours > 0,
    isInvoiced: _flag(m, const ['is_invoiced', 'isInvoiced']),
    isPaid: _flag(m, const ['is_paid', 'isPaid']),
    isVoided:
        _flag(m, const ['is_voided', 'isVoided']) ||
        _text(m, const ['voided_at', 'voidedAt']).isNotEmpty,
    isReallocated: _text(m, const ['void_kind', 'voidKind']) == 'reallocated',
    isAggregate: aggregate,
    projectId: projectId,
    projectName: inherited(const ['project_name', 'projectName']),
    clientId: inherited(const ['client_id', 'clientId']),
    clientName: inherited(const ['client_name', 'clientName']),
    taskId: _text(m, const ['task_id', 'taskId']),
    taskName: task,
    note: ttEntryNote(_text(m, const ['notes', 'description']), task),
    scopeColor: _text(m, const ['scope_color', 'scopeColor']).toUpperCase(),
  );
}

String _date(String raw) => raw.length > 10 ? raw.substring(0, 10) : raw;

bool _flag(Map<String, Object?> m, List<String> keys) =>
    keys.any((k) => m[k] == true);

String _text(Map<String, Object?> m, List<String> keys) {
  for (final k in keys) {
    final v = m[k];
    if (v == null || v is Map || v is List) continue;
    final s = '$v'.trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

double? _num(Map<String, Object?> m, List<String> keys) {
  for (final k in keys) {
    final v = m[k];
    if (v is num && v.isFinite) return v.toDouble();
    if (v is String) {
      final parsed = double.tryParse(v.trim());
      if (parsed != null && parsed.isFinite) return parsed;
    }
  }
  return null;
}
