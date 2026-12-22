import '../domain/admin_logic.dart';
import '../domain/admin_models.dart';

Object? _pick(Map<String, dynamic> json, String snake, String camel) =>
    json[snake] ?? json[camel];

String _text(Object? value) => value == null ? '' : '$value'.trim();

String? _textOrNull(Object? value) {
  final text = _text(value);
  return text.isEmpty ? null : text;
}

double? _number(Object? value) => switch (value) {
  final num n => n.toDouble(),
  final String s => double.tryParse(s.trim()),
  _ => null,
};

bool _flag(Object? value) =>
    value == true || value == 1 || value == 'true' || value == '1';

String? _day(Object? value) {
  final text = _text(value);
  return text.length < 10 ? null : text.substring(0, 10);
}

DateTime? _time(Object? value) => DateTime.tryParse(_text(value));

Map<String, dynamic> _map(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

Iterable<Map<String, dynamic>> _rows(Object? raw) {
  final list = raw is List
      ? raw
      : _map(raw)['items'] ?? _map(raw)['results'] ?? _map(raw)['data'];
  return list is List ? list.whereType<Map>().map(_map) : const [];
}

TimeTrackingRole parseTtRole(Object? value) =>
    switch (_text(value).toLowerCase().replaceAll('ё', 'е')) {
      'user' ||
      'employee' ||
      'пользователь' ||
      'сотрудник' => TimeTrackingRole.user,
      'manager' || 'менеджер' => TimeTrackingRole.manager,
      _ => TimeTrackingRole.none,
    };

AdminUser? parseAdminUser(Object? raw) {
  final json = _map(raw);
  final id = _number(json['id'])?.toInt();
  if (id == null || id <= 0) return null;
  return AdminUser(
    id: id,
    email: _text(json['email']),
    name: _text(_pick(json, 'display_name', 'displayName')),
    picture: _textOrNull(json['picture']),
    role: _text(json['role']),
    position: _textOrNull(json['position']),
    blocked: _flag(_pick(json, 'is_blocked', 'isBlocked')),
    archived: _flag(_pick(json, 'is_archived', 'isArchived')),
    ttRole: parseTtRole(_pick(json, 'time_tracking_role', 'timeTrackingRole')),
    createdAt: _time(_pick(json, 'created_at', 'createdAt')),
    updatedAt: _time(_pick(json, 'updated_at', 'updatedAt')),
    initials: _text(json['initials']).toUpperCase(),
    weeklyCapacity: _number(
      _pick(json, 'weekly_capacity_hours', 'weeklyCapacityHours'),
    ),
  );
}

AdminUser? parseTimeTrackingUser(Object? raw) {
  final json = _map(raw);
  final id = _number(json['id'] ?? _pick(json, 'auth_user_id', 'authUserId'));
  final user = parseAdminUser({...json, 'id': id});
  if (user == null) return null;
  return AdminUser(
    id: user.id,
    email: user.email,
    name: user.name,
    picture: user.picture,
    position: user.position,
    blocked: user.blocked,
    archived: user.archived,
    ttRole: parseTtRole(json['role']),
    createdAt: user.createdAt,
    updatedAt: user.updatedAt,
    weeklyCapacity: user.weeklyCapacity,
    manual:
        user.id >= manualUserIdFloor ||
        _flag(_pick(json, 'is_manual', 'isManual')),
    canTransferWithoutAccess: parseTransferFlag(json),
  );
}

bool parseTransferFlag(Object? raw) => _flag(
  _pick(
    _map(raw),
    'can_transfer_time_without_project_access',
    'canTransferTimeWithoutProjectAccess',
  ),
);

AdminUsersPage parseUsersPage(Object? raw) {
  final json = _map(raw);
  final items = [for (final row in _rows(raw)) ?parseAdminUser(row)];
  final summary = _map(json['summary']);
  int count(Object? value, [int fallback = 0]) =>
      _number(value)?.toInt() ?? fallback;
  final total = count(json['total'], items.length);
  return AdminUsersPage(
    items: items,
    total: total,
    summary: AdminUsersSummary(
      total: count(summary['total'], total),
      active: count(summary['active']),
      blocked: count(summary['blocked']),
      archived: count(summary['archived']),
      roles: {
        for (final row in _rows(summary['roles']))
          if (_text(row['name']).isNotEmpty)
            _text(row['name']): count(row['count']),
      },
    ),
  );
}

List<String> parsePositions(Object? raw) {
  final list = raw is List ? raw : _map(raw)['positions'];
  return list is List
      ? [
          for (final item in list)
            if (item is String && item.trim().isNotEmpty) item.trim(),
        ]
      : const [];
}

UserRate? parseRate(Object? raw, RateKind kind) {
  final json = _map(raw);
  final id = _text(json['id']);
  final amount = _number(json['amount']);
  if (id.isEmpty || amount == null) return null;
  final currency = _text(json['currency']).toUpperCase();
  return UserRate(
    id: id,
    kind: kind,
    amount: amount,
    currency: currency.isEmpty ? rateCurrencies.first : currency,
    from: _day(_pick(json, 'valid_from', 'validFrom')),
    to: _day(_pick(json, 'valid_to', 'validTo')),
    projectId: _textOrNull(
      _pick(json, 'applies_to_project_id', 'appliesToProjectId') ??
          _pick(json, 'project_id', 'projectId'),
    ),
  );
}

List<UserRate> parseRates(Object? raw, RateKind kind) => [
  for (final row in _rows(raw)) ?parseRate(row, kind),
];

String? parseChangedRateId(Object? raw) {
  final json = _map(raw);
  return _textOrNull(_map(_pick(json, 'new_rate', 'newRate'))['id']);
}

Map<String, String> parseClientNames(Object? raw) => {
  for (final row in _rows(raw))
    if (_text(row['id']).isNotEmpty) _text(row['id']): _text(row['name']),
};

Set<int> _ids(Object? raw) =>
    raw is List ? {for (final id in raw) ?_number(id)?.toInt()} : const {};

List<AdminProject> parseProjects(
  Object? raw,
  Map<String, String> clients, {
  required DateTime now,
}) => sortProjects([
  for (final row in _rows(raw))
    if (_text(row['id']).isNotEmpty)
      AdminProject(
        id: _text(row['id']),
        name: _textOrNull(row['name']) ?? 'Без названия',
        client: clients[_text(_pick(row, 'client_id', 'clientId'))] ?? '',
        active: projectIsActive(
          archived: _flag(_pick(row, 'is_archived', 'isArchived')),
          paused: _flag(_pick(row, 'is_paused', 'isPaused')),
          status: _text(row['status']),
          end: _textOrNull(_pick(row, 'end_date', 'endDate')),
          now: now,
        ),
        teamIds: {
          ..._ids(_pick(row, 'partnerAuthUserIds', 'partner_auth_user_ids')),
          ..._ids(
            _pick(row, 'participantAuthUserIds', 'participant_auth_user_ids'),
          ),
        },
      ),
]);

List<AdminPartner> parsePartners(Object? raw) => [
  for (final row in _rows(raw))
    if (parseAdminUser(row) case final user?)
      AdminPartner(id: user.id, name: user.title),
]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

List<String> parseProjectAccess(Object? raw) {
  final json = _map(raw);
  final list = _pick(json, 'projectIds', 'project_ids');
  return list is List
      ? {
          for (final id in list)
            if (_text(id).isNotEmpty) _text(id),
        }.toList()
      : const [];
}

class ProjectHoursPage {
  const ProjectHoursPage(this.hours, this.nextPage);

  final Map<String, double> hours;
  final int? nextPage;
}

ProjectHoursPage parseProjectHours(Object? raw, int page) {
  final hours = <String, double>{};
  for (final row in _rows(raw)) {
    final id = _text(_pick(row, 'project_id', 'projectId'));
    final value = _number(_pick(row, 'total_hours', 'totalHours')) ?? 0;
    if (id.isNotEmpty && value > 0) hours[id] = (hours[id] ?? 0) + value;
  }
  final paging = _map(_map(raw)['pagination']);
  final next = _number(_pick(paging, 'next_page', 'nextPage'))?.toInt();
  final pages = _number(_pick(paging, 'total_pages', 'totalPages')) ?? 1;
  return ProjectHoursPage(
    hours,
    next != null && next > page && page < pages ? next : null,
  );
}

List<Map<String, dynamic>> parseEntryRows(Object? raw) => _rows(raw).toList();

final _mediaPath = RegExp(r'^/?(?:api/v1/media/)?(.+)$');

String photoRequestPath(String url) {
  final uri = Uri.tryParse(url.trim());
  final path = uri?.path ?? '';
  if (path.isEmpty) throw const FormatException('Пустой адрес фото');
  if (path.startsWith('/api/v1/')) {
    return uri!.hasQuery ? '$path?${uri.query}' : path;
  }
  final embedded = path.indexOf('/api/v1/');
  if (embedded > 0) return path.substring(embedded);
  return '/api/v1/media/${_mediaPath.firstMatch(path)!.group(1)}';
}
