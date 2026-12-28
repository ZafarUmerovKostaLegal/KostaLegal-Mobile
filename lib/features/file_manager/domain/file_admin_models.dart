import 'file_models.dart';

enum ShareLevel {
  own('Свои файлы', 'Видит только файлы, которые загрузил сам'),
  read('Чтение', 'Открывает и скачивает все файлы, без изменений'),
  edit('Редактирование', 'Открывает, загружает и изменяет файлы'),
  deny('Закрыто', 'Папка и все файлы в ней скрыты'),
  none('Нет доступа', ''),
  owner('Автор файла', 'Автор видит и изменяет свой файл'),
  partner('Партнёр', 'Партнёры всегда видят всё дело');

  const ShareLevel(this.label, this.hint);

  final String label;
  final String hint;

  bool get opens => this == read || this == edit;
}

enum AccessSource {
  timeTracking('Из учёта времени'),
  acl('Явное правило'),
  both('Учёт времени + правило'),
  folder('Добавлен в папку');

  const AccessSource(this.label);

  final String label;
}

enum AccessTarget { matter, folder, document }

typedef AccessScope = ({AccessTarget target, String id});

class RuleTerms {
  const RuleTerms({this.note = '', this.until, this.suspendedUntil});

  final String note;
  final DateTime? until;
  final DateTime? suspendedUntil;

  bool get limited => until != null || suspendedUntil != null;
  bool get isEmpty => !limited && note.isEmpty;

  bool suspended(DateTime now) => suspendedUntil?.isAfter(now) ?? false;
  bool expired(DateTime now) => until != null && !until!.isAfter(now);
}

class RuleInput {
  const RuleInput({
    required this.userId,
    required this.userName,
    required this.level,
    this.terms = const RuleTerms(),
  });

  final int userId;
  final String userName;
  final String level;
  final RuleTerms terms;
}

typedef StaffPerson = ({int id, String name, String position});

class MatterRisk {
  const MatterRisk({
    this.rules = 0,
    this.walls = 0,
    this.temporary = 0,
    this.suspended = 0,
    this.folderRules = 0,
    this.folders = 0,
    this.documents = 0,
    this.pending = 0,
  });

  final int rules;
  final int walls;
  final int temporary;
  final int suspended;
  final int folderRules;
  final int folders;
  final int documents;
  final int pending;

  int get limited => temporary + suspended;
  int get special => folders + documents;
}

class SecurityMember {
  const SecurityMember({
    required this.userId,
    required this.name,
    this.position = '',
    this.source = AccessSource.timeTracking,
    this.level = FileLevel.read,
    this.effective = FileLevel.read,
    this.partner = false,
    this.rule,
    this.grantedBy = '',
    this.grantedAt,
  });

  final int userId;
  final String name;
  final String position;
  final AccessSource source;
  final FileLevel level;
  final FileLevel effective;
  final bool partner;
  final RuleTerms? rule;
  final String grantedBy;
  final DateTime? grantedAt;

  RuleTerms get terms => rule ?? const RuleTerms();
  bool get explicit => source != AccessSource.timeTracking;
}

class SecurityPlace {
  const SecurityPlace({
    required this.id,
    required this.name,
    this.folder = true,
    this.parentId,
    this.documents = 0,
    this.inherit = true,
    this.entries = 0,
    this.deny = 0,
    this.temporary = 0,
    this.restricted = false,
    this.createdBy = '',
  });

  final String id;
  final String name;
  final bool folder;
  final String? parentId;
  final int documents;
  final bool inherit;
  final int entries;
  final int deny;
  final int temporary;
  final bool restricted;
  final String createdBy;

  bool get special => entries > 0 || !inherit || restricted;
}

class MatterSecurity {
  const MatterSecurity({
    required this.matter,
    this.members = const [],
    this.folders = const [],
    this.documents = const [],
    this.pending = 0,
  });

  final FilesMatter matter;
  final List<SecurityMember> members;
  final List<SecurityPlace> folders;
  final List<SecurityPlace> documents;
  final int pending;
}

class ShareRule {
  const ShareRule({
    required this.level,
    this.effective,
    this.terms = const RuleTerms(),
    this.grantedBy = '',
    this.grantedAt,
  });

  final ShareLevel level;
  final ShareLevel? effective;
  final RuleTerms terms;
  final String grantedBy;
  final DateTime? grantedAt;
}

typedef InheritedShare = ({
  ShareLevel level,
  String folderId,
  String folderName,
});

class FolderMember {
  const FolderMember({
    required this.userId,
    required this.name,
    this.position = '',
    this.partner = false,
    this.matterLevel = FileLevel.none,
    this.source = AccessSource.timeTracking,
    this.rule,
    this.inherited,
    this.effective,
    this.files = const {},
    this.fileRules = const {},
  });

  final int userId;
  final String name;
  final String position;
  final bool partner;
  final FileLevel matterLevel;
  final AccessSource source;
  final ShareRule? rule;
  final InheritedShare? inherited;
  final ShareLevel? effective;
  final Map<String, ShareLevel> files;
  final Map<String, ShareLevel> fileRules;
}

class ShareFile {
  const ShareFile({
    required this.id,
    required this.name,
    this.kind = FileKind.file,
    this.folderId,
    this.createdById = 0,
    this.createdBy = '',
    this.restricted = false,
  });

  final String id;
  final String name;
  final FileKind kind;
  final String? folderId;
  final int createdById;
  final String createdBy;
  final bool restricted;
}

class FolderAccess {
  const FolderAccess({
    required this.id,
    required this.name,
    this.parentId,
    this.inherit = true,
    this.path = const [],
    this.matterName = '',
    this.members = const [],
    this.documents = const [],
  });

  final String id;
  final String name;
  final String? parentId;
  final bool inherit;
  final List<Crumb> path;
  final String matterName;
  final List<FolderMember> members;
  final List<ShareFile> documents;

  String get parentName =>
      path.length > 1 ? path[path.length - 2].name : 'корень дела';
}

class DocumentMember {
  const DocumentMember({
    required this.userId,
    required this.name,
    this.position = '',
    this.partner = false,
    this.owner = false,
    this.rule,
    this.viaFolder,
    this.effective = ShareLevel.none,
  });

  final int userId;
  final String name;
  final String position;
  final bool partner;
  final bool owner;
  final ShareRule? rule;
  final ShareLevel? viaFolder;
  final ShareLevel effective;
}

class DocumentAccess {
  const DocumentAccess({
    required this.id,
    required this.name,
    this.folderName = '',
    this.createdBy = '',
    this.restricted = false,
    this.members = const [],
  });

  final String id;
  final String name;
  final String folderName;
  final String createdBy;
  final bool restricted;
  final List<DocumentMember> members;
}

class ClientMatrix {
  const ClientMatrix({
    this.matters = const [],
    this.people = const [],
    this.cells = const {},
    this.explicit = const {},
  });

  final List<FilesMatter> matters;
  final List<StaffPerson> people;
  final Map<String, FileLevel> cells;
  final Set<String> explicit;
}

typedef MatrixPerson = ({
  int id,
  String name,
  String position,
  bool partner,
  FileLevel level,
});

typedef MatrixFolder = ({
  String id,
  String? parentId,
  String name,
  bool inherit,
});

class MatterMatrix {
  const MatterMatrix({
    this.folders = const [],
    this.documents = const [],
    this.truncated = false,
    this.people = const [],
    this.folderRules = const {},
    this.folderCells = const {},
    this.fileRules = const {},
  });

  final List<MatrixFolder> folders;
  final List<ShareFile> documents;
  final bool truncated;
  final List<MatrixPerson> people;
  final Map<String, ShareRule> folderRules;
  final Map<String, ShareLevel> folderCells;
  final Map<String, ShareRule> fileRules;
}

class AuditEvent {
  const AuditEvent({
    required this.id,
    this.at,
    this.userId = 0,
    this.userName = '',
    this.action = '',
    this.matterId = '',
    this.matterName = '',
    this.targetName = '',
    this.detail = '',
  });

  final String id;
  final DateTime? at;
  final int userId;
  final String userName;
  final String action;
  final String matterId;
  final String matterName;
  final String targetName;
  final String detail;
}

typedef AuditPage = ({List<AuditEvent> items, int total});

typedef AuditFilter = ({
  String query,
  Set<String> actions,
  int? userId,
  String? matterId,
});

typedef MonitoringPass = ({String token, DateTime? expiresAt});

enum DiskHealth {
  ok('Места достаточно'),
  warning('Место заканчивается'),
  critical('Критически мало места');

  const DiskHealth(this.label);

  final String label;
}

typedef DiskSpace = ({
  int total,
  int used,
  int free,
  int reserve,
  int percent,
  DiskHealth health,
});

typedef ServerTree = ({
  int matters,
  int files,
  int pending,
  int errors,
  String lastError,
  DateTime? syncedAt,
});

typedef Ranked = ({String name, int count});

class FilesStats {
  const FilesStats({
    this.documents = 0,
    this.stored = 0,
    this.unique = 0,
    this.versions = 0,
    this.checkedOut = 0,
    this.inTrash = 0,
    this.trashBytes = 0,
    this.pending = 0,
    this.uploadsWeek = 0,
    this.downloadsDay = 0,
    this.deniedDay = 0,
    this.activeUsers = const [],
    this.activeMatters = const [],
    this.topDownloaders = const [],
    this.denied = const [],
    this.disk,
    this.tree,
  });

  final int documents;
  final int stored;
  final int unique;
  final int versions;
  final int checkedOut;
  final int inTrash;
  final int trashBytes;
  final int pending;
  final int uploadsWeek;
  final int downloadsDay;
  final int deniedDay;
  final List<Ranked> activeUsers;
  final List<Ranked> activeMatters;
  final List<Ranked> topDownloaders;
  final List<AuditEvent> denied;
  final DiskSpace? disk;
  final ServerTree? tree;
}

class AddinInstall {
  const AddinInstall({
    required this.userId,
    this.userName = '',
    this.host = '',
    this.platform = '',
    this.officeVersion = '',
    this.version = '',
    this.signIn = '',
    this.sso = '',
    this.ssoError = '',
    this.ip = '',
    this.lastSeen,
    this.online = false,
  });

  final int userId;
  final String userName;
  final String host;
  final String platform;
  final String officeVersion;
  final String version;
  final String signIn;
  final String sso;
  final String ssoError;
  final String ip;
  final DateTime? lastSeen;
  final bool online;
}

typedef AddinFailure = ({
  String email,
  String host,
  String platform,
  String version,
  String error,
  String ip,
  DateTime? at,
});

class AddinReport {
  const AddinReport({
    this.installs = const [],
    this.failures = const [],
    this.online = 0,
    this.onlineUsers = 0,
    this.users = 0,
    this.total = 0,
    this.ssoProblems = 0,
    this.failed = 0,
  });

  final List<AddinInstall> installs;
  final List<AddinFailure> failures;
  final int online;
  final int onlineUsers;
  final int users;
  final int total;
  final int ssoProblems;
  final int failed;
}

class MailRule {
  const MailRule({
    required this.id,
    this.shared = false,
    this.match = '',
    this.subject = '',
    this.matterId = '',
    this.matterName = '',
    this.matterCode = '',
    this.clientName = '',
    this.folderId,
    this.folderPath = '',
    this.enabled = true,
    this.hits = 0,
    this.lastHitAt,
    this.ownerName = '',
    this.canEdit = false,
  });

  final String id;
  final bool shared;
  final String match;
  final String subject;
  final String matterId;
  final String matterName;
  final String matterCode;
  final String clientName;
  final String? folderId;
  final String folderPath;
  final bool enabled;
  final int hits;
  final DateTime? lastHitAt;
  final String ownerName;
  final bool canEdit;
}

typedef MailBox = ({
  String email,
  bool enabled,
  int filed,
  DateTime? lastRunAt,
  String lastError,
});

class MailRules {
  const MailRules({
    this.rules = const [],
    this.box,
    this.canShare = false,
    this.serverReady = true,
  });

  final List<MailRule> rules;
  final MailBox? box;
  final bool canShare;
  final bool serverReady;
}

typedef MailRuleDraft = ({
  String? id,
  String match,
  String subject,
  String matterId,
  String? folderId,
  bool shared,
});

typedef FolderTemplate = ({List<String> folders, bool canEdit});

typedef DuplicateDoc = ({MatterDoc doc, String path});

typedef DuplicateGroup = ({bool letter, List<DuplicateDoc> documents});

typedef MailOrganized = ({int moved, List<String> folders});

typedef AttachmentSaved = ({
  UploadOutcome outcome,
  String documentId,
  String? folderId,
  String folderPath,
  bool visible,
});
