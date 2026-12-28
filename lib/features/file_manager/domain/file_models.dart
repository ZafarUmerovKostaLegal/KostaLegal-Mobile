enum FileKind {
  pdf('PDF'),
  doc('Word'),
  sheet('Excel'),
  slides('PowerPoint'),
  email('Письмо'),
  image('Изображение'),
  archive('Архив'),
  text('Текст'),
  file('Файл');

  const FileKind(this.label);

  final String label;
}

enum FileLevel {
  none('Нет доступа'),
  read('Просмотр'),
  edit('Редактирование'),
  manage('Управление'),
  deny('Запрет доступа');

  const FileLevel(this.label);

  final String label;

  bool get canEdit => this == edit || this == manage;
  bool get canManage => this == manage;
}

enum FileSort {
  name('По имени'),
  date('По дате'),
  type('По типу'),
  size('По размеру');

  const FileSort(this.label);

  final String label;
}

typedef Crumb = ({String id, String name});

typedef FilePerson = ({int id, String name});

typedef FileActor = ({String name, DateTime? at});

class DiskItem {
  const DiskItem({
    required this.id,
    required this.name,
    this.folder = false,
    this.kind = FileKind.file,
    this.size = 0,
    this.count,
    this.hidden = false,
    this.parentId,
    this.updatedAt,
    this.path = const [],
  });

  final String id;
  final String name;
  final bool folder;
  final FileKind kind;
  final int size;
  final int? count;
  final bool hidden;
  final String? parentId;
  final DateTime? updatedAt;
  final List<Crumb> path;
}

class DiskView {
  const DiskView({
    this.folderId,
    this.path = const [],
    this.level = FileLevel.read,
    this.items = const [],
  });

  final String? folderId;
  final List<Crumb> path;
  final FileLevel level;
  final List<DiskItem> items;

  String get title => path.isEmpty ? 'Диск' : path.last.name;
}

typedef DiskSearch = ({List<DiskItem> items, bool truncated});

typedef DiskGrant = ({
  int userId,
  String userName,
  FileLevel level,
  String note,
});

typedef ZipLink = ({Uri uri, String name, int files, int size});

class DeletedFile {
  const DeletedFile({
    required this.id,
    required this.name,
    this.fromTask = false,
    this.size = 0,
    this.path = '',
    this.deleted = (name: '', at: null),
  });

  final String id;
  final String name;
  final bool fromTask;
  final int size;
  final String path;
  final FileActor deleted;
}

class FolderNode {
  const FolderNode({
    required this.id,
    required this.name,
    this.parentId,
    this.documents = 0,
    this.favorite = false,
    this.level,
    this.special = false,
  });

  final String id;
  final String name;
  final String? parentId;
  final int documents;
  final bool favorite;
  final FileLevel? level;
  final bool special;
}

class FilesMatter {
  const FilesMatter({
    required this.id,
    required this.name,
    this.code = '',
    this.clientName = '',
    this.closed = false,
    this.level = FileLevel.read,
    this.mine = false,
    this.documents = 0,
    this.favorite = false,
  });

  final String id;
  final String name;
  final String code;
  final String clientName;
  final bool closed;
  final FileLevel level;
  final bool mine;
  final int documents;
  final bool favorite;
}

class FilesClient {
  const FilesClient({
    required this.id,
    required this.name,
    this.archived = false,
    this.favorite = false,
    this.matters = const [],
  });

  final String id;
  final String name;
  final bool archived;
  final bool favorite;
  final List<FilesMatter> matters;
}

class FilesDirectory {
  const FilesDirectory({
    this.userId = 0,
    this.canManage = false,
    this.superAdmin = false,
    this.clients = const [],
    this.requestable = const [],
  });

  final int userId;
  final bool canManage;
  final bool superAdmin;
  final List<FilesClient> clients;
  final List<FilesMatter> requestable;
}

class MatterDoc {
  const MatterDoc({
    required this.id,
    required this.name,
    this.number = '',
    this.kind = FileKind.file,
    this.docType = '',
    this.description = '',
    this.version = 1,
    this.size = 0,
    this.folderId,
    this.matterId = '',
    this.matterName = '',
    this.clientName = '',
    this.created = (name: '', at: null),
    this.updated = (name: '', at: null),
    this.lockedById,
    this.lockedBy = '',
    this.lockedAt,
    this.favorite = false,
    this.restricted = false,
    this.readOnly = false,
    this.canShare = false,
    this.rules = 0,
  });

  final String id;
  final String name;
  final String number;
  final FileKind kind;
  final String docType;
  final String description;
  final int version;
  final int size;
  final String? folderId;
  final String matterId;
  final String matterName;
  final String clientName;
  final FileActor created;
  final FileActor updated;
  final int? lockedById;
  final String lockedBy;
  final DateTime? lockedAt;
  final bool favorite;
  final bool restricted;
  final bool readOnly;
  final bool canShare;
  final int rules;
}

class MatterView {
  const MatterView({
    required this.matter,
    this.folderId,
    this.path = const [],
    this.folders = const [],
    this.documents = const [],
  });

  final FilesMatter matter;
  final String? folderId;
  final List<Crumb> path;
  final List<FolderNode> folders;
  final List<MatterDoc> documents;
}

typedef DocVersion = ({
  int version,
  String name,
  int size,
  String comment,
  FileActor author,
});

typedef DocEvent = ({String action, String detail, FileActor author});

class DocDetail {
  const DocDetail({
    required this.doc,
    this.level = FileLevel.read,
    this.canShare = false,
    this.path = const [],
    this.versions = const [],
    this.activity = const [],
  });

  final MatterDoc doc;
  final FileLevel level;
  final bool canShare;
  final List<Crumb> path;
  final List<DocVersion> versions;
  final List<DocEvent> activity;
}

typedef FavoriteFolder = ({
  String id,
  String name,
  String matterId,
  String matterName,
});

class FilesFavorites {
  const FilesFavorites({
    this.matters = const [],
    this.folders = const [],
    this.documents = const [],
  });

  final List<FilesMatter> matters;
  final List<FavoriteFolder> folders;
  final List<MatterDoc> documents;

  bool get isEmpty => matters.isEmpty && folders.isEmpty && documents.isEmpty;
}

typedef DocSearch = ({List<MatterDoc> documents, int total});

class TrashItem {
  const TrashItem({
    required this.id,
    required this.name,
    this.folder = false,
    this.kind = FileKind.file,
    this.size = 0,
    this.documents = 0,
    this.matterName = '',
    this.clientName = '',
    this.deleted = (name: '', at: null),
    this.canPurge = false,
    this.stored = 0,
    this.archived = false,
  });

  final String id;
  final String name;
  final bool folder;
  final FileKind kind;
  final int size;
  final int documents;
  final String matterName;
  final String clientName;
  final FileActor deleted;
  final bool canPurge;
  final int stored;
  final bool archived;
}

enum RequestStatus {
  pending('На рассмотрении'),
  approved('Одобрен'),
  rejected('Отклонён');

  const RequestStatus(this.label);

  final String label;
}

class AccessRequest {
  const AccessRequest({
    required this.id,
    required this.matterName,
    this.clientName = '',
    this.user = (id: 0, name: ''),
    this.level = FileLevel.read,
    this.reason = '',
    this.status = RequestStatus.pending,
    this.createdAt,
    this.decided = (name: '', at: null),
  });

  final String id;
  final String matterName;
  final String clientName;
  final FilePerson user;
  final FileLevel level;
  final String reason;
  final RequestStatus status;
  final DateTime? createdAt;
  final FileActor decided;
}

class FileRef {
  const FileRef({
    required this.id,
    required this.name,
    this.size = 0,
    this.matter = false,
    this.version,
    this.canSave = true,
    this.keepIn,
  });

  final String id;
  final String name;
  final int size;
  final bool matter;
  final int? version;
  final bool canSave;
  final String? keepIn;
}

typedef ArchiveEntry = ({
  int index,
  String path,
  bool folder,
  int size,
  bool encrypted,
});

class ArchiveView {
  const ArchiveView({
    this.problem = '',
    this.entries = const [],
    this.total = 0,
    this.truncated = false,
    this.size = 0,
  });

  final String problem;
  final List<ArchiveEntry> entries;
  final int total;
  final bool truncated;
  final int size;
}

typedef SavedAttachment = ({String folderPath, String savedBy});

typedef MailAttachment = ({
  int index,
  String name,
  int size,
  SavedAttachment? saved,
});

class MailView {
  const MailView({
    this.subject = '',
    this.from = '',
    this.to = '',
    this.cc = '',
    this.date = '',
    this.text = '',
    this.attachments = const [],
  });

  final String subject;
  final String from;
  final String to;
  final String cc;
  final String date;
  final String text;
  final List<MailAttachment> attachments;
}

class UploadTarget {
  const UploadTarget({
    this.matterId,
    this.folderId,
    this.documentId,
    this.comment = '',
  });

  final String? matterId;
  final String? folderId;
  final String? documentId;
  final String comment;

  bool sameFolder(String? matterId, String? folderId) =>
      this.matterId == matterId && this.folderId == folderId;
}

enum UploadOutcome {
  created('Загружено'),
  version('Загружена новая версия'),
  unchanged('Без изменений — такой же файл уже есть'),
  exists('Уже есть в деле'),
  duplicate('Точно такой же файл уже есть');

  const UploadOutcome(this.label);

  final String label;
}

typedef UploadResult = ({UploadOutcome outcome, String name});

class UploadSession {
  String? remoteId;
  bool canceled = false;
}

class UploadCanceled implements Exception {
  const UploadCanceled();
}
