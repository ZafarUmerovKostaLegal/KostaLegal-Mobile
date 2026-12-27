import '../domain/corr_models.dart';

Map<Object?, Object?> _map(Object? raw) => raw is Map ? raw : const {};

String _text(Object? raw) => raw == null ? '' : '$raw'.trim();

int? _id(Object? raw) {
  final value = num.tryParse('${raw ?? ''}')?.toInt();
  return value == null || value <= 0 ? null : value;
}

int _count(Object? raw) => _id(raw) ?? 0;

DateTime? _time(Object? raw) => DateTime.tryParse(_text(raw))?.toLocal();

List<Object?> _rows(Object? raw) {
  if (raw is List) return raw;
  final body = _map(raw);
  final rows = body['items'] ?? body['users'];
  return rows is List ? rows : const [];
}

CorrPerson? parseCorrPerson(Object? raw) {
  final row = _map(raw);
  final id = _id(row['id']);
  if (id == null) return null;
  final name = _text(row['displayName'] ?? row['display_name']);
  final email = _text(row['email']);
  return CorrPerson(
    id: id,
    name: name.isNotEmpty
        ? name
        : email.isNotEmpty
        ? email
        : 'Сотрудник №$id',
    position: _text(row['position']),
  );
}

List<CorrPerson> parseCorrPeople(Object? raw) =>
    [for (final row in _rows(raw)) ?parseCorrPerson(row)]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

CorrFile? _file(Object? raw) {
  final row = _map(raw);
  final id = _text(row['id']);
  if (id.isEmpty) return null;
  final name = _text(row['fileName']);
  return CorrFile(
    id: id,
    name: name.isEmpty ? 'Файл' : name,
    mime: _text(row['contentType']).toLowerCase(),
    size: _count(row['sizeBytes']),
    kind:
        CorrFileKind.values.asNameMap()[_text(row['attachmentKind'])] ??
        CorrFileKind.attachment,
  );
}

CorrDocument? parseCorrDocument(Object? raw) {
  final row = _map(raw);
  final id = _text(row['id']);
  final direction = CorrDirection.values.asNameMap()[_text(row['direction'])];
  if (id.isEmpty || direction == null) return null;
  final status = _text(row['status']);
  final files = row['attachments'];
  return CorrDocument(
    id: id,
    direction: direction,
    status:
        CorrStatus.values.where((item) => item.key == status).firstOrNull ??
        CorrStatus.progress,
    number: _text(row['registryNumber']),
    counterparty: _text(row['counterparty']),
    subject: _text(row['subject']),
    type:
        CorrDocType.values.asNameMap()[_text(row['docType'])] ??
        CorrDocType.letter,
    registeredAt: _time(row['registeredAt']),
    createdAt: _time(row['createdAt']),
    responsibleId: _count(row['responsibleUserId']),
    responsible: parseCorrPerson(row['responsibleUser']),
    partnerId: _id(row['partnerUserId']),
    partner: parseCorrPerson(row['partnerUser']),
    commentsCount: _count(row['commentsCount']),
    hasScan: row['hasScan'] == true,
    note: _text(row['comment']),
    rejection: _text(row['rejectionComment']),
    files: files is List ? [for (final file in files) ?_file(file)] : const [],
  );
}

CorrPage parseCorrPage(Object? raw) {
  final items = [for (final row in _rows(raw)) ?parseCorrDocument(row)];
  final total = _map(raw)['total'];
  return CorrPage(
    items: items,
    total: total is num ? total.toInt() : items.length,
  );
}

CorrStats parseCorrStats(Object? raw) {
  final row = _map(raw);
  return CorrStats(
    outgoingPending: _count(row['partnerOutgoingPending']),
    incomingNew: _count(row['partnerIncomingNew']),
  );
}

CorrComment? parseCorrComment(Object? raw) {
  final row = _map(raw);
  final id = _text(row['id']);
  final text = _text(row['body']);
  final author = _id(row['authorUserId']);
  if (id.isEmpty || text.isEmpty || author == null) return null;
  return CorrComment(
    id: id,
    text: text,
    authorId: author,
    author: parseCorrPerson(row['authorUser'])?.name ?? 'Сотрудник №$author',
    createdAt: _time(row['createdAt']),
  );
}

List<CorrComment> parseCorrComments(Object? raw) => [
  for (final row in _rows(raw)) ?parseCorrComment(row),
];
