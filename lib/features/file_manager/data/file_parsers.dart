import '../domain/file_models.dart';

Map<Object?, Object?> fileMap(Object? raw) => raw is Map ? raw : const {};

List<Map<Object?, Object?>> fileRows(Object? raw) => [
  if (raw is List)
    for (final row in raw)
      if (row is Map) row,
];

String _text(Object? raw) => raw is String ? raw.trim() : '';

String? _id(Object? raw) => switch (_text(raw)) {
  '' => null,
  final text => text,
};

int _int(Object? raw) => raw is num ? raw.toInt() : 0;

final _zone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

DateTime? fileTime(Object? raw) {
  final text = _text(raw);
  if (!text.contains('T')) return null;
  return DateTime.tryParse(_zone.hasMatch(text) ? text : '${text}Z')?.toLocal();
}

FileLevel fileLevel(Object? raw, [FileLevel fallback = FileLevel.none]) =>
    FileLevel.values.asNameMap()[_text(raw)] ?? fallback;

FileKind _kind(Object? raw) =>
    FileKind.values.asNameMap()[_text(raw)] ?? FileKind.file;

FileActor _actor(Object? name, Object? at) =>
    (name: _text(name), at: fileTime(at));

List<Crumb> _path(Object? raw) => [
  for (final row in fileRows(raw))
    if (_id(row['id']) case final id?) (id: id, name: _text(row['name'])),
];

DiskItem? _diskItem(Map<Object?, Object?> row, {required bool folder}) {
  final id = _id(row['id']);
  if (id == null) return null;
  return DiskItem(
    id: id,
    name: _text(row['name']),
    folder: folder,
    kind: _kind(row['kind']),
    size: _int(row['sizeBytes']),
    count: folder && row['itemCount'] is num ? _int(row['itemCount']) : null,
    hidden: row['hidden'] == true,
    parentId: _id(row[folder ? 'parentId' : 'folderId']),
    updatedAt: fileTime(row['updatedAt']) ?? fileTime(row['createdAt']),
    path: _path(row['path']),
  );
}

List<DiskItem> _diskItems(Map<Object?, Object?> data) => [
  for (final row in fileRows(data['folders'])) ?_diskItem(row, folder: true),
  for (final row in fileRows(data['files'])) ?_diskItem(row, folder: false),
];

DiskView parseDisk(Object? raw) {
  final data = fileMap(raw);
  return DiskView(
    folderId: _id(data['folderId']),
    path: _path(data['path']),
    level: fileLevel(
      data['level'],
      data['canManage'] == true
          ? FileLevel.manage
          : data['canEdit'] == true
          ? FileLevel.edit
          : FileLevel.read,
    ),
    items: _diskItems(data),
  );
}

DiskSearch parseDiskSearch(Object? raw) {
  final data = fileMap(raw);
  return (items: _diskItems(data), truncated: data['truncated'] == true);
}

List<FolderNode> parseFolders(Object? raw) => [
  for (final row in fileRows(raw))
    if (_id(row['id']) case final id?)
      FolderNode(
        id: id,
        name: _text(row['name']),
        parentId: _id(row['parentId']),
        documents: _int(row['documents']),
        favorite: row['favorite'] == true,
        level: switch (_text(fileMap(row['access'])['level'])) {
          '' || 'own' => null,
          final level => fileLevel(level),
        },
      ),
];

List<DiskGrant> parseGrants(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['acl']))
    if (_int(row['userId']) > 0)
      (
        userId: _int(row['userId']),
        userName: _text(row['userName']),
        level: fileLevel(row['level'], FileLevel.read),
        note: _text(row['note']),
      ),
];

List<DeletedFile> parseDeleted(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['items']))
    if (_id(row['id']) case final id?)
      DeletedFile(
        id: id,
        name: _text(row['name']),
        fromTask: _text(row['source']) == 'task',
        size: _int(row['sizeBytes']),
        path: _text(row['path']),
        deleted: _actor(row['deletedBy'], row['deletedAt']),
      ),
];

List<FilePerson> parsePeople(Object? raw) => [
  for (final row in fileRows(raw is Map ? raw['items'] : raw))
    if (_int(row['id']) > 0)
      (
        id: _int(row['id']),
        name:
            [
              row['name'],
              row['displayName'],
              row['display_name'],
              row['email'],
            ].map(_text).where((name) => name.isNotEmpty).firstOrNull ??
            'Сотрудник ${_int(row['id'])}',
      ),
];

FilesMatter? _matter(Map<Object?, Object?> row, {String client = ''}) {
  final id = _id(row['id']) ?? _id(row['matterId']);
  if (id == null) return null;
  String either(String key, String other) => _id(row[key]) ?? _text(row[other]);
  return FilesMatter(
    id: id,
    name: either('name', 'matterName'),
    code: either('code', 'matterCode'),
    clientName: _id(row['clientName']) ?? client,
    closed: row['closed'] == true,
    level: fileLevel(row['level']),
    mine: row['mine'] == true,
    documents: _int(row['documents']),
    favorite: row['favorite'] == true,
  );
}

List<FilesMatter> _matters(Object? raw, {String client = ''}) => [
  for (final row in fileRows(raw)) ?_matter(row, client: client),
];

FilesDirectory parseDirectory(Object? raw) {
  final data = fileMap(raw);
  final viewer = fileMap(data['viewer']);
  return FilesDirectory(
    userId: _int(viewer['userId']),
    canManage: viewer['canManage'] == true,
    superAdmin: viewer['superAdmin'] == true,
    requestable: _matters(data['requestable']),
    clients: [
      for (final row in fileRows(data['clients']))
        if (_id(row['id']) case final id?)
          FilesClient(
            id: id,
            name: _text(row['name']),
            archived: row['archived'] == true,
            matters: _matters(row['matters'], client: _text(row['name'])),
          ),
    ],
  );
}

MatterDoc? parseDoc(Object? raw) {
  final row = fileMap(raw);
  final id = _id(row['id']);
  if (id == null) return null;
  final access = fileMap(row['access']);
  return MatterDoc(
    id: id,
    name: _text(row['name']),
    number: _text(row['docNumber']),
    kind: _kind(row['kind']),
    docType: _text(row['docType']),
    description: _text(row['description']),
    version: _int(row['version']),
    size: _int(row['sizeBytes']),
    folderId: _id(row['folderId']),
    matterId: _text(row['matterId']),
    matterName: _text(row['matterName']),
    clientName: _text(row['clientName']),
    created: _actor(row['createdBy'], row['createdAt']),
    updated: _actor(row['updatedBy'], row['updatedAt']),
    lockedById: row['checkedOutById'] is num
        ? _int(row['checkedOutById'])
        : null,
    lockedBy: _text(row['checkedOutBy']),
    lockedAt: fileTime(row['checkedOutAt']),
    favorite: row['favorite'] == true,
    restricted: access['restricted'] == true,
    readOnly: _text(access['level']) == 'read',
  );
}

List<MatterDoc> parseDocs(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['documents'])) ?parseDoc(row),
];

MatterView? parseMatter(Object? raw) {
  final data = fileMap(raw);
  final matter = _matter(
    fileMap(data['matter']),
    client: _text(fileMap(data['client'])['name']),
  );
  if (matter == null) return null;
  return MatterView(
    matter: matter,
    folderId: _id(data['folderId']),
    path: _path(data['path']),
    folders: parseFolders(data['folders']),
    documents: parseDocs(data),
  );
}

DocDetail? parseDetail(Object? raw) {
  final data = fileMap(raw);
  final doc = parseDoc(data['document']);
  if (doc == null) return null;
  return DocDetail(
    doc: doc,
    level: fileLevel(data['level']),
    path: _path(data['path']),
    versions: [
      for (final row in fileRows(data['versions']))
        (
          version: _int(row['version']),
          name: _text(row['name']),
          size: _int(row['sizeBytes']),
          comment: _text(row['comment']),
          author: _actor(row['createdBy'], row['createdAt']),
        ),
    ]..sort((a, b) => b.version.compareTo(a.version)),
    activity: [
      for (final row in fileRows(data['activity']))
        (
          action: _text(row['action']),
          detail: _text(row['detail']),
          author: _actor(row['userName'], row['at']),
        ),
    ],
  );
}

FilesFavorites parseFavorites(Object? raw) {
  final data = fileMap(raw);
  return FilesFavorites(
    matters: _matters(data['matters']),
    documents: parseDocs(data),
    folders: [
      for (final row in fileRows(data['folders']))
        if (_id(row['id']) case final id?)
          (
            id: id,
            name: _text(row['name']),
            matterId: _text(row['matterId']),
            matterName: _text(row['matterName']),
          ),
    ],
  );
}

List<TrashItem> parseTrash(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['items']))
    if (_id(row['id']) case final id?)
      TrashItem(
        id: id,
        name: _text(row['name']),
        folder: _text(row['kind']) == 'folder',
        kind: _kind(row['fileKind']),
        size: _int(row['sizeBytes']),
        documents: _int(row['documents']),
        matterName: _text(row['matterName']),
        clientName: _text(row['clientName']),
        deleted: _actor(row['deletedBy'], row['deletedAt']),
        canPurge: row['canPurge'] == true,
      ),
];

List<AccessRequest> parseRequests(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['requests']))
    if (_id(row['id']) case final id?)
      AccessRequest(
        id: id,
        matterName: _text(row['matterName']),
        clientName: _text(row['clientName']),
        user: (id: _int(row['userId']), name: _text(row['userName'])),
        level: fileLevel(row['level'], FileLevel.read),
        reason: _text(row['reason']),
        status:
            RequestStatus.values.asNameMap()[_text(row['status'])] ??
            RequestStatus.pending,
        createdAt: fileTime(row['createdAt']),
        decided: _actor(row['decidedBy'], row['decidedAt']),
      ),
];

ArchiveView parseArchive(Object? raw) {
  final data = fileMap(raw);
  if (data['supported'] != true) {
    return ArchiveView(
      problem: _id(data['reason']) ?? 'Не удалось прочитать архив',
    );
  }
  return ArchiveView(
    total: _int(data['total']),
    truncated: data['truncated'] == true,
    size: _int(data['uncompressed']),
    entries: [
      for (final row in fileRows(data['entries']))
        (
          index: _int(row['index']),
          path: _text(row['path']),
          folder: row['dir'] == true,
          size: _int(row['size']),
          encrypted: row['encrypted'] == true,
        ),
    ],
  );
}

final _dropped = RegExp(
  r'<!--.*?-->|<(style|script|head|title)\b.*?</\1\s*>',
  caseSensitive: false,
  dotAll: true,
);
final _breaks = RegExp(
  r'<br\s*/?>|</(p|div|tr|li|h[1-6]|blockquote|table)\s*>',
  caseSensitive: false,
);
final _cells = RegExp(r'</t[dh]\s*>', caseSensitive: false);
final _tags = RegExp(r'<[^>]*>');
final _entity = RegExp(r'&(#x[0-9a-f]+|#\d+|\w+);', caseSensitive: false);

const _entities = {
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'laquo': '«',
  'raquo': '»',
  'mdash': '—',
  'ndash': '–',
  'hellip': '…',
};

String htmlToText(String html) => html
    .replaceAll(_dropped, '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(_breaks, '\n')
    .replaceAll(_cells, ' ')
    .replaceAll(_tags, '')
    .replaceAllMapped(_entity, (match) {
      final name = match[1]!.toLowerCase();
      final code = name.startsWith('#x')
          ? int.tryParse(name.substring(2), radix: 16)
          : name.startsWith('#')
          ? int.tryParse(name.substring(1))
          : null;
      if (code != null && code > 0 && code <= 0x10FFFF) {
        return String.fromCharCode(code);
      }
      return _entities[name] ?? match[0]!;
    })
    .split('\n')
    .map((line) => line.replaceAll(RegExp(r'[ \u00a0\t]+'), ' ').trim())
    .join('\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

MailView parseMail(Object? raw) {
  final data = fileMap(raw);
  final text = _text(data['text']);
  return MailView(
    subject: _text(data['subject']),
    from: _text(data['from']),
    to: _text(data['to']),
    cc: _text(data['cc']),
    date: _text(data['date']),
    text: text.isNotEmpty ? text : htmlToText(_text(data['html'])),
    attachments: [
      for (final row in fileRows(data['attachments']))
        (
          index: _int(row['index']),
          name: _text(row['name']),
          size: _int(row['size']),
        ),
    ],
  );
}
