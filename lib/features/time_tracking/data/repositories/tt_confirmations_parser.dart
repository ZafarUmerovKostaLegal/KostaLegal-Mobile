import 'dart:convert';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/entities/tt_review_event.dart';

List<TtPartnerConfirmation> parseTtPartnerConfirmations(String body) =>
    _confirmations(jsonDecode(body));

TtPendingPage parseTtPendingPage(String body) {
  final decoded = jsonDecode(body);
  final items = _confirmations(decoded);
  final map = _asMap(decoded);
  if (map == null) {
    return TtPendingPage(
      items: items,
      pageSize: items.isEmpty ? 1 : items.length,
      total: items.length,
    );
  }
  final counts = _asMap(map['priorityCounts'] ?? map['priority_counts']);
  return TtPendingPage(
    items: items,
    page: _int(map, 'page') ?? 1,
    pageSize: _int(map, 'pageSize', 'page_size') ?? 50,
    total: _int(map, 'total') ?? items.length,
    counts: counts == null
        ? null
        : TtPriorityCounts(
            all: _int(counts, 'all') ?? 0,
            red: _int(counts, 'red') ?? 0,
            yellow: _int(counts, 'yellow') ?? 0,
            green: _int(counts, 'green') ?? 0,
          ),
  );
}

TtPartnerConfirmation parseTtPartnerConfirmation(String body) =>
    _confirmation(_asMap(jsonDecode(body))) ??
    (throw const ServerException('Некорректный ответ сервера'));

List<TtReportComment> parseTtReportComments(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! List) return const [];
  return [for (final raw in decoded) ?_comment(_asMap(raw))];
}

TtReportComment parseTtReportComment(String body) =>
    _comment(_asMap(jsonDecode(body))) ??
    (throw const ServerException('Некорректный ответ сервера'));

List<TtReviewEvent> parseTtReviewEvents(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! List) return const [];
  return [for (final raw in decoded) ?_reviewEvent(_asMap(raw))];
}

TtReviewEvent? _reviewEvent(Map<String, Object?>? m) {
  if (m == null) return null;
  final kind = TtReviewEventKind.values.asNameMap()[_str(m, 'kind')];
  final at = DateTime.tryParse(_str(m, 'at'));
  if (kind == null || at == null) return null;
  return TtReviewEvent(
    id: _str(m, 'id'),
    kind: kind,
    at: at,
    from: _str(m, 'from'),
    to: _str(m, 'to'),
    actorId: _int(m, 'actorAuthUserId', 'actor_auth_user_id') ?? 0,
    legacy: m['legacy'] == true,
  );
}

Map<String, String> parseTtScopeNames(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! List) return const {};
  return {
    for (final raw in decoded)
      if (_asMap(raw) case final m? when _str(m, 'color').isNotEmpty)
        _str(m, 'color').toUpperCase(): _str(m, 'description'),
  };
}

List<TtPartnerConfirmation> _confirmations(Object? decoded) {
  final list = decoded is List
      ? decoded
      : (decoded is Map && decoded['items'] is List)
      ? decoded['items'] as List
      : const [];
  return [for (final raw in list) ?_confirmation(_asMap(raw))];
}

TtPartnerConfirmation? _confirmation(Map<String, Object?>? m) {
  if (m == null) return null;
  final id = _str(m, 'id');
  if (id.isEmpty) return null;
  final signatures = m['signatures'];
  return TtPartnerConfirmation(
    id: id,
    title: _str(m, 'title'),
    status: _str(m, 'status'),
    dateFrom: _date(_str(m, 'dateFrom', 'date_from')),
    dateTo: _date(_str(m, 'dateTo', 'date_to')),
    projectId: _str(m, 'projectId', 'project_id'),
    projectName: _str(m, 'projectName', 'project_name'),
    clientName: _str(m, 'clientName', 'client_name'),
    priority: TtReviewPriority.parse(
      m['reviewPriority'] ?? m['review_priority'],
    ),
    submittedBy:
        _int(m, 'submittedByAuthUserId', 'submitted_by_auth_user_id') ?? 0,
    requiredPartnerIds: _ids(
      m['requiredPartnerAuthUserIds'] ?? m['required_partner_auth_user_ids'],
    ),
    pendingPartnerIds: _ids(
      m['pendingPartnerAuthUserIds'] ?? m['pending_partner_auth_user_ids'],
    ),
    signatures: [
      if (signatures is List)
        for (final raw in signatures) ?_signature(_asMap(raw)),
    ],
    commentsCount: _int(m, 'commentsCount', 'comments_count') ?? 0,
    lastComment: _comment(_asMap(m['lastComment'] ?? m['last_comment'])),
    entryCount: _int(m, 'entryCount', 'entry_count'),
    isEmpty: m['isEmpty'] == true || m['is_empty'] == true,
    invoiceId: _str(m, 'invoiceId', 'invoice_id'),
    snapshotId: _str(m, 'snapshotId', 'snapshot_id'),
    createdAt: _str(m, 'createdAt', 'created_at'),
    updatedAt: _str(m, 'updatedAt', 'updated_at'),
  );
}

TtPartnerSignature? _signature(Map<String, Object?>? m) {
  if (m == null) return null;
  final id = _int(m, 'partnerAuthUserId', 'partner_auth_user_id');
  if (id == null) return null;
  return TtPartnerSignature(
    partnerId: id,
    confirmedAt: _str(m, 'confirmedAt', 'confirmed_at'),
  );
}

TtReportComment? _comment(Map<String, Object?>? m) {
  if (m == null) return null;
  final id = _str(m, 'id');
  final text = _str(m, 'text');
  if (id.isEmpty || text.isEmpty) return null;
  return TtReportComment(
    id: id,
    authorId: _int(m, 'authUserId', 'auth_user_id') ?? 0,
    text: text,
    createdAt: _str(m, 'createdAt', 'created_at'),
    updatedAt: _str(m, 'updatedAt', 'updated_at'),
  );
}

List<int> _ids(Object? raw) => [
  if (raw is List)
    for (final v in raw)
      if (int.tryParse('$v') case final id?) id,
];

String _date(String raw) => raw.length > 10 ? raw.substring(0, 10) : raw;

Map<String, Object?>? _asMap(Object? v) =>
    v is Map ? Map<String, Object?>.from(v) : null;

String _str(Map<String, Object?> m, String key, [String? alias]) =>
    '${m[key] ?? (alias == null ? null : m[alias]) ?? ''}'.trim();

int? _int(Map<String, Object?> m, String key, [String? alias]) =>
    num.tryParse(_str(m, key, alias))?.toInt();
