import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/file_manager/domain/file_admin_models.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';
import 'package:kosta_legal/features/file_manager/domain/files_admin_repository.dart';

import 'file_test_support.dart';

mixin _Calls {
  final calls = <String>[];
  String? error;
  int status = 500;

  Future<T> record<T>(String call, T value) async {
    calls.add(call);
    if (error case final error?) throw ServerException(error, status);
    return value;
  }
}

class FakeAccess with _Calls implements FilesAccessRepository {
  final rules = <RuleInput>[];
  bool inherits = true;
  bool restricted = false;
  List<SecurityMember> members = [
    const SecurityMember(
      userId: 5,
      name: 'Анна',
      position: 'Юрист',
      level: FileLevel.edit,
      effective: FileLevel.edit,
    ),
    const SecurityMember(
      userId: 6,
      name: 'Борис',
      source: AccessSource.both,
      level: FileLevel.deny,
      effective: FileLevel.deny,
      rule: RuleTerms(note: 'Конфликт интересов'),
      grantedBy: 'Мария',
    ),
    const SecurityMember(
      userId: 1,
      name: 'Мария',
      partner: true,
      level: FileLevel.manage,
      effective: FileLevel.manage,
    ),
  ];
  List<FolderMember> folderMembers = const [
    FolderMember(
      userId: 5,
      name: 'Анна',
      matterLevel: FileLevel.edit,
      effective: ShareLevel.own,
      files: {'1': ShareLevel.read},
    ),
    FolderMember(
      userId: 6,
      name: 'Борис',
      effective: ShareLevel.deny,
      inherited: (level: ShareLevel.deny, folderId: 'a', folderName: 'Письма'),
    ),
  ];

  static const file = ShareFile(
    id: '1',
    name: 'Договор.pdf',
    kind: FileKind.pdf,
    folderId: 'b',
    createdById: 6,
    createdBy: 'Борис',
  );

  @override
  Future<List<StaffPerson>> staff() => record('staff', const [
    (id: 5, name: 'Анна', position: 'Юрист'),
    (id: 8, name: 'Вера', position: 'Помощник'),
  ]);

  @override
  Future<Map<String, MatterRisk>> overview() => record('overview', const {
    'm1': MatterRisk(rules: 2, walls: 1, pending: 3, folders: 1),
  });

  @override
  Future<MatterSecurity> security(String matterId) => record(
    'security $matterId',
    MatterSecurity(
      matter: const FilesMatter(id: 'm1', name: 'Сделка'),
      pending: 1,
      members: members,
      folders: const [
        SecurityPlace(id: 'a', name: 'Письма', documents: 2),
        SecurityPlace(
          id: 'b',
          name: 'Входящие',
          parentId: 'a',
          entries: 1,
          inherit: false,
        ),
      ],
      documents: const [
        SecurityPlace(
          id: '1',
          name: 'Договор.pdf',
          folder: false,
          parentId: 'b',
          restricted: true,
        ),
      ],
    ),
  );

  @override
  Future<FolderAccess> folder(String id) => record(
    'folder $id',
    FolderAccess(
      id: id,
      name: 'Входящие',
      parentId: 'a',
      inherit: inherits,
      path: const [(id: 'a', name: 'Письма'), (id: 'b', name: 'Входящие')],
      members: folderMembers,
      documents: const [file],
    ),
  );

  @override
  Future<DocumentAccess> document(String id) => record(
    'document $id',
    DocumentAccess(
      id: id,
      name: 'Договор.pdf',
      folderName: 'Письма',
      createdBy: 'Борис',
      restricted: restricted,
      members: const [
        DocumentMember(userId: 6, name: 'Борис', owner: true),
        DocumentMember(
          userId: 5,
          name: 'Анна',
          effective: ShareLevel.read,
          viaFolder: ShareLevel.read,
        ),
      ],
    ),
  );

  @override
  Future<void> putRule(AccessScope scope, RuleInput rule) {
    rules.add(rule);
    return record(
      'put ${scope.target.name} ${scope.id} ${rule.userId} ${rule.level}',
      null,
    );
  }

  @override
  Future<void> dropRule(AccessScope scope, int userId) =>
      record('drop ${scope.target.name} ${scope.id} $userId', null);

  @override
  Future<void> inherit(String folderId, {required bool on}) {
    inherits = on;
    return record('inherit $folderId $on', null);
  }

  @override
  Future<void> restrict(String documentId, {required bool on}) {
    restricted = on;
    return record('restrict $documentId $on', null);
  }

  @override
  Future<ClientMatrix> clientMatrix(String clientId) => record(
    'clientMatrix $clientId',
    const ClientMatrix(
      matters: [
        FilesMatter(id: 'm1', name: 'Сделка', code: 'AL-1'),
        FilesMatter(id: 'm2', name: 'Налоги', closed: true),
      ],
      people: [
        (id: 5, name: 'Анна', position: 'Юрист'),
        (id: 6, name: 'Борис', position: ''),
      ],
      cells: {'5:m1': FileLevel.edit, '6:m1': FileLevel.deny},
      explicit: {'6:m1'},
    ),
  );

  @override
  Future<MatterMatrix> matterMatrix(String matterId) => record(
    'matterMatrix $matterId',
    const MatterMatrix(
      folders: [
        (id: 'a', parentId: null, name: 'Письма', inherit: true),
        (id: 'b', parentId: 'a', name: 'Входящие', inherit: false),
      ],
      documents: [
        file,
        ShareFile(id: '2', name: 'Общий.txt', createdById: 9),
      ],
      people: [
        (
          id: 5,
          name: 'Анна',
          position: 'Юрист',
          partner: false,
          level: FileLevel.edit,
        ),
        (
          id: 1,
          name: 'Мария',
          position: 'Партнёр',
          partner: true,
          level: FileLevel.manage,
        ),
      ],
      folderCells: {'5:a': ShareLevel.read},
      folderRules: {'5:a': ShareRule(level: ShareLevel.read)},
    ),
  );
}

class FakeAdmin with _Calls implements FilesAdminRepository {
  final filters = <AuditFilter>[];
  List<AuditEvent> events = [
    AuditEvent(
      id: '1',
      at: DateTime(2026, 5, 4, 10, 30),
      userId: 5,
      userName: 'Анна',
      action: 'download',
      matterName: 'Сделка',
      targetName: 'Договор.pdf',
    ),
    AuditEvent(
      id: '2',
      at: DateTime(2026, 5, 3, 9),
      userId: 6,
      userName: 'Борис',
      action: 'denied',
      matterName: 'Спор',
      targetName: 'Иск; черновик.docx',
    ),
  ];
  int? total;
  DateTime? passUntil;
  FilesStats data = const FilesStats(
    documents: 40,
    unique: 1024,
    pending: 2,
    deniedDay: 1,
    activeUsers: [(name: 'Анна', count: 12)],
    disk: (
      total: 1000,
      used: 900,
      free: 100,
      reserve: 50,
      percent: 90,
      health: DiskHealth.warning,
    ),
    tree: (
      matters: 3,
      files: 9,
      pending: 0,
      errors: 0,
      lastError: '',
      syncedAt: null,
    ),
  );
  MailRules mail = const MailRules(
    canShare: true,
    box: (
      email: 'anna@example.test',
      enabled: false,
      filed: 0,
      lastRunAt: null,
      lastError: '',
    ),
    rules: [
      MailRule(
        id: 'r1',
        match: '@client.test',
        subject: 'счёт, invoice',
        matterId: 'm1',
        matterName: 'Сделка',
        hits: 4,
        canEdit: true,
      ),
    ],
  );
  MailRuleDraft? draft;
  FolderTemplate layout = (
    folders: ['Correspondence/Emails', 'Contracts'],
    canEdit: true,
  );
  List<String>? saved;

  @override
  Future<AuditPage> audit(
    AuditFilter filter, {
    int limit = 100,
    int offset = 0,
  }) {
    filters.add(filter);
    return record('audit $limit $offset', (
      items: offset == 0 ? events : const <AuditEvent>[],
      total: total ?? events.length,
    ));
  }

  @override
  Future<MonitoringPass> unlock(String password) =>
      record('unlock $password', (token: 'pass', expiresAt: passUntil));

  @override
  Future<FilesStats> stats(String token) => record('stats $token', data);

  @override
  Future<void> rebuildTree(String token) => record('rebuild $token', null);

  @override
  Future<int> erase(TrashItem item) => record('erase ${item.id}', 2048);

  @override
  Future<AddinReport> addins() => record(
    'addins',
    AddinReport(
      online: 1,
      onlineUsers: 1,
      users: 2,
      total: 3,
      failed: 1,
      installs: const [
        AddinInstall(
          userId: 5,
          userName: 'Анна',
          host: 'outlook',
          platform: 'windows',
          version: '1.10.0',
          online: true,
        ),
        AddinInstall(
          userId: 6,
          userName: 'Борис',
          host: 'word',
          version: '1.9.2',
          sso: 'failed',
        ),
      ],
      failures: [
        (
          email: '',
          host: 'excel',
          platform: 'mac',
          version: '',
          error: 'Нет согласия',
          ip: '',
          at: DateTime(2026, 5),
        ),
      ],
    ),
  );

  @override
  Future<MailRules> mailRules() => record('mailRules', mail);

  @override
  Future<void> saveMailRule(MailRuleDraft draft) {
    this.draft = draft;
    return record('saveMailRule ${draft.id}', null);
  }

  @override
  Future<void> switchMailRule(String id, {required bool on}) =>
      record('switchMailRule $id $on', null);

  @override
  Future<void> deleteMailRule(String id) => record('deleteMailRule $id', null);

  @override
  Future<void> autofile({required bool on}) => record('autofile $on', null);

  @override
  Future<FolderTemplate> template() => record('template', layout);

  @override
  Future<void> saveTemplate(List<String> folders) {
    saved = folders;
    return record('saveTemplate', null);
  }

  @override
  Future<void> resetTemplate() => record('resetTemplate', null);

  @override
  Future<List<DuplicateGroup>> duplicates(String matterId) =>
      record('duplicates $matterId', [
        (
          letter: false,
          documents: [
            (doc: testDoc('1', name: 'Акт.pdf'), path: 'Письма'),
            (doc: testDoc('2', name: 'Акт (копия).pdf'), path: ''),
          ],
        ),
      ]);

  @override
  Future<MailOrganized> organizeMail(String matterId, String folderId) =>
      record('organize $matterId $folderId', (moved: 2, folders: ['Анна']));

  @override
  Future<AttachmentSaved> saveAttachment(
    String documentId,
    int index,
    String? folderId,
  ) => record('attachment $documentId $index $folderId', (
    outcome: UploadOutcome.created,
    documentId: '9',
    folderId: folderId,
    folderPath: 'Письма',
    visible: true,
  ));
}
