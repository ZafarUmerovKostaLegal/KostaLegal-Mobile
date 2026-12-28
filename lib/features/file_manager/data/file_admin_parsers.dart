import '../../../core/auth/hidden_accounts.dart';
import '../domain/file_admin_models.dart';
import '../domain/file_models.dart';
import 'file_parsers.dart';

ShareLevel? _share(Object? raw) => ShareLevel.values.asNameMap()[fileText(raw)];

AccessSource _source(Object? raw) =>
    AccessSource.values.asNameMap()[fileText(raw)] ?? AccessSource.timeTracking;

RuleTerms _terms(Map<Object?, Object?> row) => RuleTerms(
  note: fileText(row['note']),
  until: fileTime(row['until']),
  suspendedUntil: fileTime(row['suspendedUntil']),
);

String _person(Object? raw, int id, String Function(int id) nameOf) {
  final name = fileText(raw);
  if (name.isNotEmpty && !name.contains('@')) return name;
  final known = nameOf(id);
  if (known.isNotEmpty) return known;
  return name.isEmpty ? 'Сотрудник $id' : name;
}

typedef StaffLookup = StaffPerson? Function(int id);

List<StaffPerson> parseStaff(Object? raw) => [
  for (final row in fileRows(raw is Map ? raw['items'] : raw))
    if (fileInt(row['id']) > 0 &&
        row['is_blocked'] != true &&
        row['is_archived'] != true &&
        row['isBlocked'] != true &&
        row['isArchived'] != true)
      if ([
            row['name'],
            row['displayName'],
            row['display_name'],
            row['email'],
          ].map(fileText).where((name) => name.isNotEmpty).firstOrNull
          case final name?
          when !isHiddenSystemUser(email: fileText(row['email']), name: name))
        (
          id: fileInt(row['id']),
          name: name,
          position: fileText(row['position']),
        ),
];

Map<String, MatterRisk> parseOverview(Object? raw) => {
  for (final MapEntry(:key, :value) in fileMap(fileMap(raw)['matters']).entries)
    if (value is Map)
      '$key': MatterRisk(
        rules: fileInt(value['rules']),
        walls: fileInt(value['walls']),
        temporary: fileInt(value['temporary']),
        suspended: fileInt(value['suspended']),
        folderRules: fileInt(value['folderRules']),
        folders: fileInt(value['folders']),
        documents: fileInt(value['documents']),
        pending: fileInt(value['pending']),
      ),
};

SecurityPlace? _place(Map<Object?, Object?> row, {required bool folder}) {
  final id = fileId(row['id']);
  if (id == null) return null;
  return SecurityPlace(
    id: id,
    name: fileText(row['name']),
    folder: folder,
    parentId: fileId(row[folder ? 'parentId' : 'folderId']),
    documents: fileInt(row['documents']),
    inherit: row['inherit'] != false,
    entries: fileInt(row['entries']),
    deny: fileInt(row['deny']),
    temporary: fileInt(row['temporary']),
    restricted: row['restricted'] == true,
    createdBy: fileText(row['createdBy']),
  );
}

MatterSecurity? parseSecurity(Object? raw, StaffLookup staff) {
  final data = fileMap(raw);
  final matter = parseFilesMatter(fileMap(data['matter']));
  if (matter == null) return null;
  final rules = {
    for (final row in fileRows(data['acl'])) fileInt(row['userId']): row,
  };
  final rows = fileRows(data['effective']);
  final known = {for (final row in rows) fileInt(row['userId'])};
  SecurityMember member(int id, Map<Object?, Object?> row) {
    final rule = rules[id];
    final level = fileLevel(row['level'], fileLevel(rule?['level']));
    final person = staff(id);
    return SecurityMember(
      userId: id,
      name: _person(
        row['name'] ?? row['userName'],
        id,
        (id) => person?.name ?? '',
      ),
      position: fileId(row['position']) ?? person?.position ?? '',
      source: rule == null
          ? AccessSource.timeTracking
          : _source(row['source'] ?? 'acl'),
      level: level,
      effective: fileLevel(row['effective'], level),
      partner: row['partner'] == true,
      rule: rule == null ? null : _terms(rule),
      grantedBy: fileText(rule?['grantedBy']),
      grantedAt: fileTime(rule?['grantedAt']),
    );
  }

  return MatterSecurity(
    matter: matter,
    pending: fileInt(data['pendingRequests']),
    members: [
      for (final row in rows)
        if (fileInt(row['userId']) case final id when id > 0) member(id, row),
      for (final MapEntry(key: id, value: row) in rules.entries)
        if (id > 0 && !known.contains(id)) member(id, row),
    ],
    folders: [
      for (final row in fileRows(data['folders'])) ?_place(row, folder: true),
    ],
    documents: [
      for (final row in fileRows(data['documents']))
        ?_place(row, folder: false),
    ],
  );
}

ShareRule? _rule(Object? raw) {
  if (raw is! Map) return null;
  final level = _share(raw['level']);
  if (level == null) return null;
  return ShareRule(
    level: level,
    effective: _share(raw['effective']),
    terms: _terms(raw),
    grantedBy: fileText(raw['grantedBy']),
    grantedAt: fileTime(raw['grantedAt']),
  );
}

Map<String, ShareLevel> _levels(Object? raw) => {
  for (final MapEntry(:key, :value) in fileMap(raw).entries)
    '$key': ?_share(value),
};

ShareFile? _shareFile(Map<Object?, Object?> row) {
  final id = fileId(row['id']);
  if (id == null) return null;
  return ShareFile(
    id: id,
    name: fileText(row['name']),
    kind: parseKind(row['kind']),
    folderId: fileId(row['folderId']),
    createdById: fileInt(row['createdById']),
    createdBy: fileText(row['createdBy']),
    restricted: row['restricted'] == true,
  );
}

FolderAccess? parseFolderAccess(Object? raw, StaffLookup staff) {
  final data = fileMap(raw);
  final folder = fileMap(data['folder']);
  final id = fileId(folder['id']);
  if (id == null) return null;
  return FolderAccess(
    id: id,
    name: fileText(folder['name']),
    parentId: fileId(folder['parentId']),
    inherit: folder['inherit'] != false,
    path: parsePath(folder['path']),
    matterName: fileText(fileMap(data['matter'])['name']),
    documents: [
      for (final row in fileRows(data['documents'])) ?_shareFile(row),
    ],
    members: [
      for (final row in fileRows(data['members']))
        if (fileInt(row['userId']) case final userId when userId > 0)
          FolderMember(
            userId: userId,
            name: _person(row['name'], userId, (id) => staff(id)?.name ?? ''),
            position: fileId(row['position']) ?? staff(userId)?.position ?? '',
            partner: row['partner'] == true,
            matterLevel: fileLevel(row['matterLevel']),
            source: _source(row['source']),
            rule: _rule(row['entry']),
            inherited: switch (row['inherited']) {
              final Map<Object?, Object?> from => switch (_share(
                from['level'],
              )) {
                final level? => (
                  level: level,
                  folderId: fileText(from['folderId']),
                  folderName: fileText(from['folderName']),
                ),
                null => null,
              },
              _ => null,
            },
            effective: _share(row['effective']),
            files: _levels(row['files']),
            fileRules: _levels(row['fileRules']),
          ),
    ],
  );
}

DocumentAccess? parseDocumentAccess(Object? raw, StaffLookup staff) {
  final data = fileMap(raw);
  final doc = fileMap(data['document']);
  final id = fileId(doc['id']);
  if (id == null) return null;
  return DocumentAccess(
    id: id,
    name: fileText(doc['name']),
    folderName: fileText(doc['folderName']),
    createdBy: fileText(doc['createdBy']),
    restricted: doc['restricted'] == true,
    members: [
      for (final row in fileRows(data['members']))
        if (fileInt(row['userId']) case final userId when userId > 0)
          DocumentMember(
            userId: userId,
            name: _person(row['name'], userId, (id) => staff(id)?.name ?? ''),
            position: fileId(row['position']) ?? staff(userId)?.position ?? '',
            partner: row['partner'] == true,
            owner: row['owner'] == true,
            rule: _rule(row['entry']),
            viaFolder: _share(row['viaFolder']),
            effective: _share(row['effective']) ?? ShareLevel.none,
          ),
    ],
  );
}

ClientMatrix parseClientMatrix(Object? raw, StaffLookup staff) {
  final data = fileMap(raw);
  return ClientMatrix(
    matters: parseFilesMatters(data['matters']),
    people: [
      for (final row in fileRows(data['users']))
        if (fileInt(row['userId']) case final id when id > 0)
          (
            id: id,
            name: _person(row['name'], id, (id) => staff(id)?.name ?? ''),
            position: fileId(row['position']) ?? staff(id)?.position ?? '',
          ),
    ],
    cells: {
      for (final MapEntry(:key, :value) in fileMap(data['cells']).entries)
        '$key': fileLevel(value),
    },
    explicit: {
      if (data['explicit'] case final List<Object?> keys)
        for (final key in keys) '$key',
    },
  );
}

Map<String, ShareRule> _rules(Object? raw) => {
  for (final MapEntry(:key, :value) in fileMap(raw).entries)
    if ('$key'.contains(':')) '$key': ?_rule(value),
};

MatterMatrix parseMatterMatrix(Object? raw, StaffLookup staff) {
  final data = fileMap(raw);
  return MatterMatrix(
    truncated: data['truncated'] == true,
    folders: [
      for (final row in fileRows(data['folders']))
        if (fileId(row['id']) case final id?)
          (
            id: id,
            parentId: fileId(row['parentId']),
            name: fileText(row['name']),
            inherit: row['inherit'] != false,
          ),
    ],
    documents: [
      for (final row in fileRows(data['documents'])) ?_shareFile(row),
    ],
    people: [
      for (final row in fileRows(data['people']))
        if (fileInt(row['userId']) case final id when id > 0)
          (
            id: id,
            name: _person(row['name'], id, (id) => staff(id)?.name ?? ''),
            position: fileId(row['position']) ?? staff(id)?.position ?? '',
            partner: row['partner'] == true,
            level: fileLevel(row['matterLevel']),
          ),
    ],
    folderRules: _rules(data['folderRules']),
    folderCells: _levels(data['folderCells']),
    fileRules: _rules(data['fileRules']),
  );
}

AuditEvent _event(Map<Object?, Object?> row) => AuditEvent(
  id: '${row['id']}',
  at: fileTime(row['at']),
  userId: fileInt(row['userId']),
  userName: fileText(row['userName']),
  action: fileText(row['action']),
  matterId: fileText(row['matterId']),
  matterName: fileText(row['matterName']),
  targetName: fileText(row['targetName']),
  detail: fileText(row['detail']),
);

AuditPage parseAudit(Object? raw) {
  final data = fileMap(raw);
  final items = fileRows(data['items']).map(_event).toList();
  return (
    items: items,
    total: data['total'] is num ? fileInt(data['total']) : items.length,
  );
}

MonitoringPass parsePass(Object? raw) {
  final data = fileMap(raw);
  final expires = fileInt(data['expiresAt']);
  return (
    token: fileText(data['token']),
    expiresAt: expires <= 0
        ? null
        : DateTime.fromMillisecondsSinceEpoch(expires * 1000),
  );
}

List<Ranked> _ranked(Object? raw, String count) => [
  for (final row in fileRows(raw))
    (name: fileText(row['name']), count: fileInt(row[count])),
];

FilesStats parseStats(Object? raw) {
  final data = fileMap(raw);
  final disk = data['disk'];
  final tree = data['tree'];
  return FilesStats(
    documents: fileInt(data['documents']),
    stored: fileInt(data['storedBytes']),
    unique: fileInt(data['uniqueBytes']),
    versions: fileInt(data['versions']),
    checkedOut: fileInt(data['checkedOut']),
    inTrash: fileInt(data['inTrash']),
    trashBytes: fileInt(data['trashBytes']),
    pending: fileInt(data['pendingRequests']),
    uploadsWeek: fileInt(data['uploadsWeek']),
    downloadsDay: fileInt(data['downloadsDay']),
    deniedDay: fileInt(data['deniedDay']),
    activeUsers: _ranked(data['activeUsers'], 'events'),
    activeMatters: _ranked(data['activeMatters'], 'events'),
    topDownloaders: _ranked(data['topDownloaders'], 'downloads'),
    denied: fileRows(data['recentDenied']).map(_event).toList(),
    disk: disk is! Map
        ? null
        : (
            total: fileInt(disk['totalBytes']),
            used: fileInt(disk['usedBytes']),
            free: fileInt(disk['freeBytes']),
            reserve: fileInt(disk['reserveBytes']),
            percent: disk['usedPercent'] is num
                ? (disk['usedPercent'] as num).round()
                : 0,
            health:
                DiskHealth.values.asNameMap()[fileText(disk['level'])] ??
                DiskHealth.ok,
          ),
    tree: tree is! Map
        ? null
        : (
            matters: fileInt(tree['matters']),
            files: fileInt(tree['files']),
            pending: fileInt(tree['pending']),
            errors: fileInt(tree['errors']),
            lastError: fileText(tree['lastError']),
            syncedAt:
                fileTime(tree['lastSyncAt']) ??
                fileTime(tree['lastFullSyncAt']),
          ),
  );
}

AddinReport parseAddins(Object? raw) {
  final data = fileMap(raw);
  final summary = fileMap(data['summary']);
  return AddinReport(
    online: fileInt(summary['online']),
    onlineUsers: fileInt(summary['onlineUsers']),
    users: fileInt(summary['users']),
    total: fileInt(summary['installs']),
    ssoProblems: fileInt(summary['ssoProblems']),
    failed: fileInt(summary['signinFailures']),
    installs: [
      for (final row in fileRows(data['clients']))
        AddinInstall(
          userId: fileInt(row['userId']),
          userName: fileText(row['userName']),
          host: fileText(row['host']),
          platform: fileText(row['platform']),
          officeVersion: fileText(row['officeVersion']),
          version: fileText(row['addinVersion']),
          signIn: fileText(row['authMethod']),
          sso: fileText(row['ssoStatus']),
          ssoError: fileText(row['ssoError']),
          ip: fileText(row['ip']),
          lastSeen: fileTime(row['lastSeen']),
          online: row['online'] == true,
        ),
    ],
    failures: [
      for (final row in fileRows(data['failures']))
        (
          email: fileText(row['email']),
          host: fileText(row['host']),
          platform: fileText(row['platform']),
          version: fileText(row['addinVersion']),
          error: fileText(row['error']),
          ip: fileText(row['ip']),
          at: fileTime(row['at']),
        ),
    ],
  );
}

MailRules parseMailRules(Object? raw) {
  final data = fileMap(raw);
  final box = data['mailbox'];
  return MailRules(
    canShare: data['canShare'] == true,
    serverReady: data['serverReady'] == true,
    box: box is! Map
        ? null
        : (
            email: fileText(box['email']),
            enabled: box['enabled'] == true,
            filed: fileInt(box['filedTotal']),
            lastRunAt: fileTime(box['lastRunAt']),
            lastError: fileText(box['lastError']),
          ),
    rules: [
      for (final row in fileRows(data['rules']))
        if (fileId(row['id']) case final id?)
          MailRule(
            id: id,
            shared: fileText(row['scope']) == 'shared',
            match: fileText(row['match']),
            subject: fileText(row['subject']),
            matterId: fileText(row['matterId']),
            matterName: fileText(row['matterName']),
            matterCode: fileText(row['matterCode']),
            clientName: fileText(row['clientName']),
            folderId: fileId(row['folderId']),
            folderPath: fileText(row['folderPath']),
            enabled: row['enabled'] == true,
            hits: fileInt(row['hits']),
            lastHitAt: fileTime(row['lastHitAt']),
            ownerName: fileText(row['ownerName']),
            canEdit: row['canEdit'] == true,
          ),
    ],
  );
}

FolderTemplate parseTemplate(Object? raw) {
  final data = fileMap(raw);
  return (
    canEdit: data['canEdit'] == true,
    folders: [
      if (data['folders'] case final List<Object?> folders)
        for (final folder in folders) ?fileId(folder),
    ],
  );
}

List<DuplicateGroup> parseDuplicates(Object? raw) => [
  for (final row in fileRows(fileMap(raw)['groups']))
    (
      letter: fileText(row['reason']) == 'message',
      documents: [
        for (final item in fileRows(row['documents']))
          if (parseDoc(item) case final doc?)
            (
              doc: doc,
              path: parsePath(
                item['folderPath'],
              ).map((crumb) => crumb.name).join(' / '),
            ),
      ],
    ),
];

MailOrganized parseOrganized(Object? raw) {
  final data = fileMap(raw);
  return (
    moved: fileInt(data['moved']),
    folders: [
      if (data['folders'] case final List<Object?> folders)
        for (final folder in folders) ?fileId(folder),
    ],
  );
}

AttachmentSaved parseSaved(Object? raw) {
  final data = fileMap(raw);
  return (
    outcome:
        UploadOutcome.values.asNameMap()[fileText(data['status'])] ??
        UploadOutcome.created,
    documentId: fileText(fileMap(data['document'])['id']),
    folderId: fileId(data['folderId']),
    folderPath: fileText(data['folderPath']),
    visible: data['visible'] != false,
  );
}
