import '../domain/entities/vacation_models.dart';
import '../domain/entities/vacation_schedule_models.dart';
import '../domain/utils/vacation_logic.dart';
import '../domain/utils/vacation_staff.dart';

extension on Map<Object?, Object?> {
  Object? at(String key) =>
      this[key] ??
      this[key.replaceAllMapped(
        RegExp('_(.)'),
        (match) => match[1]!.toUpperCase(),
      )];
}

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
    final kind = _str(item['kind']) ?? _str(item.at('code_name'));
    if (kind == null) continue;
    final code = _int(item.at('kind_code') ?? item['code']);
    out.add(
      LeaveKind(
        code: code,
        kind: kind,
        label: kind == 'day_off'
            ? leaveKindLabel(kind, code)
            : _str(item.at('label_ru')) ??
                  _str(item['label']) ??
                  leaveKindLabel(kind, code),
        description: _str(item['description']),
      ),
    );
  }
  return out;
}

LeaveBalance parseLeaveBalance(Map<String, dynamic> o) {
  final flexMax = _int(o.at('flexible_days_max'), 7);
  final flexUsed = _int(o.at('flexible_days_used'));
  final min = _int(o.at('min_continuous_days'), 14);
  return LeaveBalance(
    year: _int(o['year']),
    entitledDays: _int(o.at('entitled_days')),
    usedDays: _int(o.at('used_days')),
    pendingDays: _int(o.at('pending_days')),
    remainingDays: _int(o.at('remaining_days')),
    continuousSatisfied: o.at('continuous_14_satisfied') == true,
    minContinuousDays: min < 1 ? 14 : min,
    flexibleDaysMax: flexMax < 0 ? 0 : flexMax,
    flexibleDaysUsed: flexUsed < 0 ? 0 : flexUsed,
    flexibleDaysRemaining: o.at('flexible_days_remaining') == null
        ? (flexMax - flexUsed).clamp(0, flexMax)
        : _int(o.at('flexible_days_remaining')).clamp(0, 1 << 20),
  );
}

List<VacationPartner> parsePartners(Object? raw) {
  final out = <VacationPartner>[];
  for (final item in _items(raw)) {
    if (item is! Map) continue;
    final id = _intOrNull(item.at('user_id') ?? item['id']);
    if (id == null) continue;
    final email = _str(item['email']);
    out.add(
      VacationPartner(
        userId: id,
        name:
            _str(item.at('display_name')) ??
            _str(item.at('full_name')) ??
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
  final from = _ymd(item.at('date_from'));
  final to = _ymd(item.at('date_to'));
  if (id == null || from.isEmpty || to.isEmpty) return null;
  final kind = _str(item['kind']) ?? '';
  return LeaveRequest(
    id: id,
    status: leaveStatusFromApi(_str(item['status'])),
    kind: kind,
    kindCode: _int(item.at('kind_code')),
    employeeUserId: _intOrNull(item.at('employee_user_id')),
    employeeName:
        _str(item.at('employee_full_name')) ??
        _str(item.at('employee_email')) ??
        'Сотрудник',
    employeeEmail: _str(item.at('employee_email')),
    employeePosition: _str(item.at('employee_position')),
    partnerUserId: _intOrNull(item.at('partner_user_id')),
    partnerName:
        _str(item.at('partner_full_name')) ?? _str(item.at('partner_email')),
    partnerEmail: _str(item.at('partner_email')),
    dateFrom: from,
    dateTo: to,
    daysCount:
        _intOrNull(item.at('days_count')) ?? leaveDaysInclusive(from, to),
    reason: _str(item['reason']),
    decisionAt: _date(item.at('decision_at')),
    decisionReason: _str(item.at('decision_reason')),
    finalDecisionAt: _date(item.at('final_decision_at')),
    finalDecisionReason: _str(item.at('final_decision_reason')),
    managingPartnerName: _str(item.at('managing_partner_full_name')),
    managingPartnerEmail: _str(item.at('managing_partner_email')),
    filedByUserId: _intOrNull(item.at('filed_by_user_id')),
    filedByName: _str(item.at('filed_by_name')),
    createdAt: _date(item.at('created_at')),
  );
}

List<LeaveRequest> parseLeaveRequests(Object? raw) => [
  for (final item in _items(raw)) ?parseLeaveRequest(item),
];

List<AbsenceDay> parseAbsenceDays(Object? raw) {
  final out = <AbsenceDay>[];
  for (final item in _items(raw)) {
    if (item is! Map) continue;
    final employeeId = _intOrNull(item.at('employee_id'));
    final date = _ymd(item.at('absence_on'));
    if (employeeId == null || date.isEmpty) continue;
    out.add(
      AbsenceDay(
        employeeId: employeeId,
        name: _str(item.at('full_name')) ?? 'Сотрудник',
        date: date,
        kind: _str(item['kind']) ?? '',
        kindCode: _int(item.at('kind_code')),
      ),
    );
  }
  return out;
}

LeaveBadge parseLeaveBadge(Map<String, dynamic> o) => LeaveBadge(
  toDecide: _int(o.at('to_decide_count') ?? o['count']),
  minePending: _int(o.at('mine_pending_count')),
);

Set<int> _ids(Object? raw) => {
  if (raw is List)
    for (final id in raw.map(_intOrNull))
      if (id != null && id > 0) id,
};

List<VacationTeam> parseVacationTeams(Object? raw) => [
  for (final item in _items(raw))
    if (item is Map)
      if (_str('${item['id'] ?? ''}') case final id?)
        if (item.at('is_archived') != true)
          VacationTeam(
            id: id,
            name: _str(item['name']) ?? 'Команда',
            memberIds: {
              ..._ids([item.at('partner_auth_user_id')]),
              ..._ids(item.at('member_auth_user_ids')),
            },
          ),
];

SchedulePerson? _person(Object? item) {
  if (item is! Map) return null;
  final id = _intOrNull(item['id']);
  if (id == null || id <= 0) return null;
  return SchedulePerson(
    id: id,
    name: _str(item.at('full_name')) ?? 'Сотрудник',
    authUserId: _intOrNull(item.at('auth_user_id')),
    email: _str(item['email']),
    note: _str(item.at('planned_period_note')),
  );
}

List<SchedulePerson> parseSchedulePeople(Object? raw) => [
  for (final item in _items(raw)) ?_person(item),
];

RosterHidden parseRosterHidden(Object? raw) => raw is Map
    ? RosterHidden(
        userIds: _ids(raw.at('auth_user_ids')),
        personIds: _ids(raw.at('employee_ids')),
      )
    : const RosterHidden();

LeaveDocument? parseLeaveDocument(Object? item) {
  if (item is! Map) return null;
  final id = _intOrNull(item.at('leave_request_id'));
  final from = _ymd(item.at('date_from'));
  final to = _ymd(item.at('date_to'));
  if (id == null || from.isEmpty || to.isEmpty) return null;
  return LeaveDocument(
    requestId: id,
    from: from,
    to: to,
    kind: _str(item['kind']) ?? '',
    signed: item['signed'] == true,
    signedBy: _str(item.at('signed_by_name')),
  );
}

PersonSchedule? parsePersonSchedule(Object? raw) {
  final person = _person(raw);
  if (person == null || raw is! Map) return null;
  return PersonSchedule(
    person: person,
    days: [
      for (final item in _items(raw.at('absence_days')))
        if (item is Map)
          if (_ymd(item.at('absence_on')) case final date when date.isNotEmpty)
            PersonDay(
              id: _intOrNull(item['id']),
              date: date,
              kind: _str(item['kind']) ?? '',
              kindCode: _int(item.at('kind_code')),
            ),
    ]..sort((a, b) => a.date.compareTo(b.date)),
    documents: [
      for (final item in _items(raw.at('leave_documents')))
        ?parseLeaveDocument(item),
    ],
  );
}

List<ManualEntry> parseManualEntries(Object? raw) => [
  for (final item in _items(raw))
    if (item is Map)
      if (_intOrNull(item['id']) case final id?)
        ManualEntry(
          id: id,
          title:
              _str(item.at('label_ru')) ??
              leaveKindLabel(
                _str(item['kind']) ?? '',
                _int(item.at('kind_code')),
              ),
          from: _ymd(item.at('date_from')),
          to: _ymd(item.at('date_to')),
          reason: _str(item['reason']),
          author: _str(item.at('created_by_name')),
          files: [
            for (final file in _items(item['documents']))
              if (file is Map)
                if (_intOrNull(file['id']) case final fileId?)
                  EntryFile(
                    id: fileId,
                    name:
                        _str(file.at('original_filename')) ??
                        'Документ $fileId',
                  ),
          ],
        ),
];

List<StaffOption> parseTrackedStaff(
  Object? raw, {
  required bool withAccounts,
  required int selfId,
}) => [
  for (final item in _items(raw))
    if (item is Map)
      if (_intOrNull(item['id']) case final id? when id != selfId)
        if (item.at('is_archived') != true && item.at('is_blocked') != true)
          if (withAccounts ||
              item.at('is_manual') == true ||
              id >= manualUserIdFloor)
            if (_str(item.at('display_name')) ?? _str(item['email'])
                case final name?)
              StaffOption(
                userId: id,
                name: name,
                position: _str(item['position']),
                email: _str(item['email']),
              ),
];

List<StaffOption> parseLinkOptions(Object? raw) => sortStaff([
  for (final item in _items(raw))
    if (item is Map)
      if (_intOrNull(item['id']) case final id?)
        if (item.at('is_archived') != true &&
            item.at('is_blocked') != true &&
            !isServiceAccount(
              _str(item['email']),
              _str(item.at('display_name')),
            ))
          StaffOption(
            userId: id,
            name:
                _str(item.at('display_name')) ??
                _str(item['email']) ??
                'Пользователь $id',
            position: _str(item['position']),
            email: _str(item['email']),
          ),
]);
