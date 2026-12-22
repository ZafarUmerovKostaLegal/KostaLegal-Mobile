import '../domain/entities/vacation_models.dart';
import '../domain/utils/vacation_logic.dart';

int _int(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v.trim()) ?? fallback;
  return fallback;
}

int? _intOrNull(Object? v) {
  if (v == null || v == '') return null;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

String? _str(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

DateTime? _date(Object? v) {
  final s = _str(v);
  return s == null ? null : DateTime.tryParse(s)?.toLocal();
}

String _ymd(Object? v) => (_str(v) ?? '').split('T').first;

List<Object?> _items(Object? raw) {
  if (raw is List) return raw;
  if (raw is Map && raw['items'] is List) return raw['items'] as List;
  return const [];
}

List<LeaveKind> parseLeaveKinds(Object? raw) {
  final out = <LeaveKind>[];
  for (final item in _items(raw)) {
    if (item is! Map) continue;
    final kind = _str(item['kind']) ?? _str(item['code_name']);
    if (kind == null) continue;
    final code = _int(item['kind_code'] ?? item['code']);
    out.add(
      LeaveKind(
        code: code,
        kind: kind,
        label: kind == 'day_off'
            ? leaveKindLabel(kind, code)
            : _str(item['label_ru']) ??
                  _str(item['label']) ??
                  leaveKindLabel(kind, code),
        description: _str(item['description']),
      ),
    );
  }
  return out;
}

LeaveBalance parseLeaveBalance(Map<String, dynamic> o) {
  final flexMax = _int(o['flexible_days_max'], 7);
  final flexUsed = _int(o['flexible_days_used']);
  final min = _int(o['min_continuous_days'], 14);
  return LeaveBalance(
    year: _int(o['year']),
    entitledDays: _int(o['entitled_days']),
    usedDays: _int(o['used_days']),
    pendingDays: _int(o['pending_days']),
    remainingDays: _int(o['remaining_days']),
    continuousSatisfied: o['continuous_14_satisfied'] == true,
    minContinuousDays: min < 1 ? 14 : min,
    flexibleDaysMax: flexMax < 0 ? 0 : flexMax,
    flexibleDaysUsed: flexUsed < 0 ? 0 : flexUsed,
    flexibleDaysRemaining: o['flexible_days_remaining'] == null
        ? (flexMax - flexUsed).clamp(0, flexMax)
        : _int(o['flexible_days_remaining']).clamp(0, 1 << 20),
  );
}

List<VacationPartner> parsePartners(Object? raw) {
  final out = <VacationPartner>[];
  for (final item in _items(raw)) {
    if (item is! Map) continue;
    final id = _intOrNull(item['user_id'] ?? item['id']);
    if (id == null) continue;
    final email = _str(item['email']);
    out.add(
      VacationPartner(
        userId: id,
        name:
            _str(item['display_name']) ??
            _str(item['full_name']) ??
            email ??
            '#$id',
        email: email,
        position: _str(item['position']),
      ),
    );
  }
  out.sort((a, b) => a.name.compareTo(b.name));
  return out;
}

LeaveRequest? parseLeaveRequest(Object? item) {
  if (item is! Map) return null;
  final id = _intOrNull(item['id']);
  final from = _ymd(item['date_from']);
  final to = _ymd(item['date_to']);
  if (id == null || from.isEmpty || to.isEmpty) return null;
  final kind = _str(item['kind']) ?? '';
  return LeaveRequest(
    id: id,
    status: leaveStatusFromApi(_str(item['status'])),
    kind: kind,
    kindCode: _int(item['kind_code']),
    employeeUserId: _intOrNull(item['employee_user_id']),
    employeeName:
        _str(item['employee_full_name']) ??
        _str(item['employee_email']) ??
        'Сотрудник',
    employeeEmail: _str(item['employee_email']),
    employeePosition: _str(item['employee_position']),
    partnerUserId: _intOrNull(item['partner_user_id']),
    partnerName: _str(item['partner_full_name']) ?? _str(item['partner_email']),
    partnerEmail: _str(item['partner_email']),
    dateFrom: from,
    dateTo: to,
    daysCount: _intOrNull(item['days_count']) ?? leaveDaysInclusive(from, to),
    reason: _str(item['reason']),
    decisionAt: _date(item['decision_at']),
    decisionReason: _str(item['decision_reason']),
    finalDecisionAt: _date(item['final_decision_at']),
    finalDecisionReason: _str(item['final_decision_reason']),
    managingPartnerName: _str(item['managing_partner_full_name']),
    managingPartnerEmail: _str(item['managing_partner_email']),
    filedByUserId: _intOrNull(item['filed_by_user_id']),
    filedByName: _str(item['filed_by_name']),
    createdAt: _date(item['created_at']),
  );
}

List<LeaveRequest> parseLeaveRequests(Object? raw) => [
  for (final item in _items(raw)) ?parseLeaveRequest(item),
];

List<AbsenceDay> parseAbsenceDays(Object? raw) {
  final out = <AbsenceDay>[];
  for (final item in _items(raw)) {
    if (item is! Map) continue;
    final employeeId = _intOrNull(item['employee_id']);
    final date = _ymd(item['absence_on']);
    if (employeeId == null || date.isEmpty) continue;
    out.add(
      AbsenceDay(
        employeeId: employeeId,
        name: _str(item['full_name']) ?? 'Сотрудник',
        date: date,
        kind: _str(item['kind']) ?? '',
        kindCode: _int(item['kind_code']),
      ),
    );
  }
  return out;
}

LeaveBadge parseLeaveBadge(Map<String, dynamic> o) => LeaveBadge(
  toDecide: _int(o['to_decide_count'] ?? o['toDecideCount'] ?? o['count']),
  minePending: _int(o['mine_pending_count'] ?? o['minePendingCount']),
);
