import '../domain/file_models.dart';

Map<Object?, Object?> fileMap(Object? raw) => raw is Map ? raw : const {};

List<Map<Object?, Object?>> fileRows(Object? raw) => [
  if (raw is List)
    for (final row in raw)
      if (row is Map) row,
];

String fileText(Object? raw) => raw is String ? raw.trim() : '';

String? fileId(Object? raw) => switch (fileText(raw)) {
  '' => null,
  final text => text,
};

int fileInt(Object? raw) => raw is num ? raw.toInt() : 0;

final _zone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

DateTime? fileTime(Object? raw) {
  final text = fileText(raw);
  if (!text.contains('T')) return null;
  return DateTime.tryParse(_zone.hasMatch(text) ? text : '${text}Z')?.toLocal();
}

FileLevel fileLevel(Object? raw, [FileLevel fallback = FileLevel.none]) =>
    FileLevel.values.asNameMap()[fileText(raw)] ?? fallback;

FileKind parseKind(Object? raw) =>
    FileKind.values.asNameMap()[fileText(raw)] ?? FileKind.file;

FileActor parseActor(Object? name, Object? at) =>
    (name: fileText(name), at: fileTime(at));

List<Crumb> parsePath(Object? raw) => [
  for (final row in fileRows(raw))
    if (fileId(row['id']) case final id?) (id: id, name: fileText(row['name'])),
];

DiskItem? _diskItem(Map<Object?, Object?> row, {required bool folder}) {
  final id = fileId(row['id']);
  if (id == null) return null;
  return DiskItem(
    id: id,
    name: fileText(row['name']),
    folder: folder,
    kind: parseKind(row['kind']),
    size: fileInt(row['sizeBytes']),
    count: folder && row['itemCount'] is num ? fileInt(row['itemCount']) : null,
    hidden: row['hidden'] == true,
    parentId: fileId(row[folder ? 'parentId' : 'folderId']),
    updatedAt: fileTime(row['updatedAt']) ?? fileTime(row['createdAt']),
    path: parsePath(row['path']),
  );
}

List<DiskItem> _diskItems(Map<Object?, Object?> data) => [
  for (final row in fileRows(data['folders'])) ?_diskItem(row, folder: true),
  for (final row in fileRows(data['files'])) ?_diskItem(row, folder: false),
];

DiskView parseDisk(Object? raw) {
  final data = fileMap(raw);
  return DiskView(
    folderId: fileId(data['folderId']),
    path: parsePath(data['path']),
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
    if (fileId(row['id']) case final id?)
      FolderNode(
        id: id,
        name: fileText(row['name']),
        parentId: fileId(row['parentId']),
        documents: fileInt(row['documents']),
        favorite: row['favorite'] == true,
        level: switch (fileText(fileMap(row['access'])['level'])) {
          '' || 'own' => null,
          final level => fileLevel(level),
        },
        special:
            fileInt(fileMap(row['access'])['entries']) > 0 ||
            fileMap(row['access'])['inherit'] == false,
      ),
];

List<DiskGrant> parseGrants(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['acl']))
    if (fileInt(row['userId']) > 0)
      (
        userId: fileInt(row['userId']),
        userName: fileText(row['userName']),
        level: fileLevel(row['level'], FileLevel.read),
        note: fileText(row['note']),
      ),
];

List<DeletedFile> parseDeleted(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['items']))
    if (fileId(row['id']) case final id?)
      DeletedFile(
        id: id,
        name: fileText(row['name']),
        fromTask: fileText(row['source']) == 'task',
        size: fileInt(row['sizeBytes']),
        path: fileText(row['path']),
        deleted: parseActor(row['deletedBy'], row['deletedAt']),
      ),
];

List<FilePerson> parsePeople(Object? raw) => [
  for (final row in fileRows(raw is Map ? raw['items'] : raw))
    if (fileInt(row['id']) > 0)
      (
        id: fileInt(row['id']),
        name:
            [
              row['name'],
              row['displayName'],
              row['display_name'],
              row['email'],
            ].map(fileText).where((name) => name.isNotEmpty).firstOrNull ??
            'Сотрудник ${fileInt(row['id'])}',
      ),
];

FilesMatter? parseFilesMatter(Map<Object?, Object?> row, {String client = ''}) {
  final id = fileId(row['id']) ?? fileId(row['matterId']);
  if (id == null) return null;
  String either(String key, String other) =>
      fileId(row[key]) ?? fileText(row[other]);
  return FilesMatter(
    id: id,
    name: either('name', 'matterName'),
    code: either('code', 'matterCode'),
    clientName: fileId(row['clientName']) ?? client,
    closed: row['closed'] == true,
    level: fileLevel(row['level']),
    mine: row['mine'] == true,
    documents: fileInt(row['documents']),
    favorite: row['favorite'] == true,
  );
}

List<FilesMatter> parseFilesMatters(Object? raw, {String client = ''}) => [
  for (final row in fileRows(raw)) ?parseFilesMatter(row, client: client),
];

FilesDirectory parseDirectory(Object? raw) {
  final data = fileMap(raw);
  final viewer = fileMap(data['viewer']);
  return FilesDirectory(
    userId: fileInt(viewer['userId']),
    canManage: viewer['canManage'] == true,
    superAdmin: viewer['superAdmin'] == true,
    requestable: parseFilesMatters(data['requestable']),
    clients: [
      for (final row in fileRows(data['clients']))
        if (fileId(row['id']) case final id?)
          FilesClient(
            id: id,
            name: fileText(row['name']),
            archived: row['archived'] == true,
            favorite: row['favorite'] == true,
            matters: parseFilesMatters(
              row['matters'],
              client: fileText(row['name']),
            ),
          ),
    ],
  );
}

MatterDoc? parseDoc(Object? raw) {
  final row = fileMap(raw);
  final id = fileId(row['id']);
  if (id == null) return null;
  final access = fileMap(row['access']);
  return MatterDoc(
    id: id,
    name: fileText(row['name']),
    number: fileText(row['docNumber']),
    kind: parseKind(row['kind']),
    docType: fileText(row['docType']),
    description: fileText(row['description']),
    version: fileInt(row['version']),
    size: fileInt(row['sizeBytes']),
    folderId: fileId(row['folderId']),
    matterId: fileText(row['matterId']),
    matterName: fileText(row['matterName']),
    clientName: fileText(row['clientName']),
    created: parseActor(row['createdBy'], row['createdAt']),
    updated: parseActor(row['updatedBy'], row['updatedAt']),
    lockedById: row['checkedOutById'] is num
        ? fileInt(row['checkedOutById'])
        : null,
    lockedBy: fileText(row['checkedOutBy']),
    lockedAt: fileTime(row['checkedOutAt']),
    favorite: row['favorite'] == true,
    restricted: access['restricted'] == true,
    readOnly: fileText(access['level']) == 'read',
    canShare: access['mine'] == true,
    rules: fileInt(access['entries']),
  );
}

List<MatterDoc> parseDocs(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['documents'])) ?parseDoc(row),
];

MatterView? parseMatter(Object? raw) {
  final data = fileMap(raw);
  final matter = parseFilesMatter(
    fileMap(data['matter']),
    client: fileText(fileMap(data['client'])['name']),
  );
  if (matter == null) return null;
  return MatterView(
    matter: matter,
    folderId: fileId(data['folderId']),
    path: parsePath(data['path']),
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
    canShare: data['canManageAccess'] == true,
    path: parsePath(data['path']),
    versions: [
      for (final row in fileRows(data['versions']))
        (
          version: fileInt(row['version']),
          name: fileText(row['name']),
          size: fileInt(row['sizeBytes']),
          comment: fileText(row['comment']),
          author: parseActor(row['createdBy'], row['createdAt']),
        ),
    ]..sort((a, b) => b.version.compareTo(a.version)),
    activity: [
      for (final row in fileRows(data['activity']))
        (
          action: fileText(row['action']),
          detail: fileText(row['detail']),
          author: parseActor(row['userName'], row['at']),
        ),
    ],
  );
}

FilesFavorites parseFavorites(Object? raw) {
  final data = fileMap(raw);
  return FilesFavorites(
    matters: parseFilesMatters(data['matters']),
    documents: parseDocs(data),
    folders: [
      for (final row in fileRows(data['folders']))
        if (fileId(row['id']) case final id?)
          (
            id: id,
            name: fileText(row['name']),
            matterId: fileText(row['matterId']),
            matterName: fileText(row['matterName']),
          ),
    ],
  );
}

List<TrashItem> parseTrash(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['items']))
    if (fileId(row['id']) case final id?)
      TrashItem(
        id: id,
        name: fileText(row['name']),
        folder: fileText(row['kind']) == 'folder',
        kind: parseKind(row['fileKind']),
        size: fileInt(row['sizeBytes']),
        documents: fileInt(row['documents']),
        matterName: fileText(row['matterName']),
        clientName: fileText(row['clientName']),
        deleted: parseActor(row['deletedBy'], row['deletedAt']),
        canPurge: row['canPurge'] == true,
        stored: fileInt(row['storedBytes']),
        archived: fileText(row['purgedAt']).isNotEmpty,
      ),
];

List<AccessRequest> parseRequests(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['requests']))
    if (fileId(row['id']) case final id?)
      AccessRequest(
        id: id,
        matterName: fileText(row['matterName']),
        clientName: fileText(row['clientName']),
        user: (id: fileInt(row['userId']), name: fileText(row['userName'])),
        level: fileLevel(row['level'], FileLevel.read),
        reason: fileText(row['reason']),
        status:
            RequestStatus.values.asNameMap()[fileText(row['status'])] ??
            RequestStatus.pending,
        createdAt: fileTime(row['createdAt']),
        decided: parseActor(row['decidedBy'], row['decidedAt']),
      ),
];

ArchiveView parseArchive(Object? raw) {
  final data = fileMap(raw);
  if (data['supported'] != true) {
    return ArchiveView(
      problem: fileId(data['reason']) ?? 'Не удалось прочитать архив',
    );
  }
  return ArchiveView(
    total: fileInt(data['total']),
    truncated: data['truncated'] == true,
    size: fileInt(data['uncompressed']),
    entries: [
      for (final row in fileRows(data['entries']))
        (
          index: fileInt(row['index']),
          path: fileText(row['path']),
          folder: row['dir'] == true,
          size: fileInt(row['size']),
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
  final text = fileText(data['text']);
  return MailView(
    subject: fileText(data['subject']),
    from: fileText(data['from']),
    to: fileText(data['to']),
    cc: fileText(data['cc']),
    date: fileText(data['date']),
    text: text.isNotEmpty ? text : htmlToText(fileText(data['html'])),
    attachments: [
      for (final row in fileRows(data['attachments']))
        (
          index: fileInt(row['index']),
          name: fileText(row['name']),
          size: fileInt(row['size']),
          saved: switch (row['saved']) {
            final Map<Object?, Object?> saved => (
              folderPath: fileText(saved['folderPath']),
              savedBy: fileText(saved['savedBy']),
            ),
            _ => null,
          },
        ),
    ],
  );
}
