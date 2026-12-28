import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';
import 'package:kosta_legal/features/file_manager/domain/file_repository.dart';

class FakeDisk implements DiskRepository {
  final calls = <String>[];
  String? error;
  FileLevel level = FileLevel.manage;
  List<DeletedFile> trash = [
    DeletedFile(
      id: 'x',
      name: 'старый.pdf',
      size: 2048,
      path: 'Архив',
      deleted: (name: 'Мария', at: DateTime(2026, 3)),
    ),
    const DeletedFile(id: 'y', name: 'вложение.pdf', fromTask: true),
  ];
  List<DiskGrant> acl = [
    (userId: 5, userName: 'Анна', level: FileLevel.read, note: ''),
  ];
  List<DiskItem> root = const [
    DiskItem(id: 'f1', name: 'Договоры', folder: true, count: 1),
    DiskItem(id: 'f2', name: 'Пустая', folder: true, count: 0),
    DiskItem(id: 'd1', name: 'Отчёт 10.txt', kind: FileKind.text, size: 20),
    DiskItem(id: 'd2', name: 'Отчёт 2.txt', kind: FileKind.text, size: 900),
  ];
  Completer<void>? gate;

  Future<T> _do<T>(String call, T value) async {
    calls.add(call);
    await gate?.future;
    if (error case final error?) throw ServerException(error);
    return value;
  }

  String _ids(List<DiskItem> items) => items.map((item) => item.id).join(',');

  @override
  Future<DiskView> browse(String? folderId, {bool hidden = false}) => _do(
    'browse $folderId $hidden',
    folderId == null
        ? DiskView(level: level, items: root)
        : DiskView(
            level: level,
            folderId: folderId,
            path: [(id: folderId, name: 'Договоры')],
            items: const [
              DiskItem(
                id: 'd3',
                name: 'Аренда.pdf',
                kind: FileKind.pdf,
                size: 4000,
                parentId: 'f1',
              ),
            ],
          ),
  );

  @override
  Future<DiskSearch> search(
    String query, {
    String? folderId,
    bool hidden = false,
  }) => _do('search $query $folderId', (
    items: [
      if (query == 'аренда')
        const DiskItem(
          id: 'd3',
          name: 'Аренда.pdf',
          kind: FileKind.pdf,
          size: 4000,
          parentId: 'f1',
          path: [(id: 'f1', name: 'Договоры')],
        ),
    ],
    truncated: false,
  ));

  @override
  Future<List<FolderNode>> tree({bool hidden = false}) => _do('tree', const [
    FolderNode(id: 'f1', name: 'Договоры'),
    FolderNode(id: 'f3', name: '2026', parentId: 'f1'),
    FolderNode(id: 'f2', name: 'Пустая'),
  ]);

  @override
  Future<void> createFolder(String name, String? parentId) =>
      _do('create $name $parentId', null);

  @override
  Future<void> rename(DiskItem item, String name) =>
      _do('rename ${item.id} $name', null);

  @override
  Future<void> hide(List<DiskItem> items, {required bool hidden}) =>
      _do('hide ${_ids(items)} $hidden', null);

  @override
  Future<void> transfer(
    List<DiskItem> items,
    String? targetId, {
    required bool copy,
  }) => _do('${copy ? 'copy' : 'move'} ${_ids(items)} $targetId', null);

  @override
  Future<void> remove(List<DiskItem> items) =>
      _do('remove ${_ids(items)}', null);

  @override
  Future<ZipLink> zip(List<DiskItem> items, String name) =>
      _do('zip ${_ids(items)} $name', (
        uri: Uri.parse('https://files.example/zip'),
        name: '$name.zip',
        files: 2,
        size: 10,
      ));

  @override
  Future<List<DiskGrant>> grants(String? folderId) =>
      _do('grants $folderId', acl);

  @override
  Future<void> grant(String? folderId, DiskGrant grant) =>
      _do('grant $folderId ${grant.userId} ${grant.level.name}', null);

  @override
  Future<void> revoke(String? folderId, int userId) =>
      _do('revoke $folderId $userId', null);

  @override
  Future<List<DeletedFile>> deleted() => _do('deleted', trash);

  @override
  Future<void> restore(String id) async {
    await _do('restore $id', null);
    trash = [
      for (final file in trash)
        if (file.id != id) file,
    ];
  }

  @override
  Future<List<FilePerson>> colleagues() =>
      _do('colleagues', const [(id: 5, name: 'Анна'), (id: 6, name: 'Борис')]);
}

MatterDoc testDoc(
  String id, {
  String? name,
  FileKind kind = FileKind.text,
  int? lockedById,
  String lockedBy = '',
  bool favorite = false,
  bool readOnly = false,
}) => MatterDoc(
  id: id,
  name: name ?? 'Документ $id.txt',
  number: 'KL-000001',
  kind: kind,
  size: 40,
  version: 2,
  matterId: 'm1',
  matterName: 'Сделка',
  clientName: 'Альфа',
  created: (name: 'Мария', at: DateTime(2026, 2, 3, 10)),
  updated: (name: 'Мария', at: DateTime(2026, 2, 4, 10)),
  lockedById: lockedById,
  lockedBy: lockedBy,
  favorite: favorite,
  readOnly: readOnly,
);

class FakeMatters implements MattersRepository {
  final calls = <String>[];
  String? error;
  bool manager = true;
  bool superAdmin = false;
  FileLevel level = FileLevel.manage;
  MatterDoc doc = testDoc('1');
  List<TrashItem> bin = const [
    TrashItem(
      id: 't1',
      name: 'Черновик.docx',
      kind: FileKind.doc,
      size: 300,
      matterName: 'Сделка',
      canPurge: true,
    ),
    TrashItem(id: 't2', name: 'Письма', folder: true, documents: 3),
  ];
  List<AccessRequest> asked = const [
    AccessRequest(
      id: 'r1',
      matterName: 'Спор',
      clientName: 'Бета',
      user: (id: 6, name: 'Борис'),
      reason: 'Нужно подготовить иск',
    ),
  ];

  Future<T> _do<T>(String call, T value) async {
    calls.add(call);
    if (error case final error?) throw ServerException(error);
    return value;
  }

  FilesMatter get matter =>
      FilesMatter(id: 'm1', name: 'Сделка', level: level, documents: 1);

  @override
  Future<FilesDirectory> directory() => _do(
    'directory',
    FilesDirectory(
      userId: 7,
      canManage: manager,
      superAdmin: superAdmin,
      clients: [
        FilesClient(
          id: 'c1',
          name: 'Альфа',
          matters: [
            FilesMatter(
              id: 'm1',
              name: 'Сделка',
              code: 'AL-1',
              clientName: 'Альфа',
              level: level,
              mine: true,
              documents: 1,
            ),
            const FilesMatter(
              id: 'm2',
              name: 'Налоги',
              clientName: 'Альфа',
              closed: true,
            ),
          ],
        ),
      ],
      requestable: const [
        FilesMatter(id: 'm9', name: 'Спор', clientName: 'Бета'),
      ],
    ),
  );

  @override
  Future<MatterView> browse(String matterId, String? folderId) => _do(
    'browse $matterId $folderId',
    MatterView(
      matter: matter,
      folderId: folderId,
      path: folderId == null ? const [] : const [(id: 'a', name: 'Письма')],
      folders: const [
        FolderNode(id: 'a', name: 'Письма', documents: 1),
        FolderNode(id: 'b', name: 'Входящие', parentId: 'a'),
      ],
      documents: folderId == null ? [doc] : const [],
    ),
  );

  @override
  Future<void> createFolder(String matterId, String name, String? parentId) =>
      _do('create $matterId $name $parentId', null);

  @override
  Future<void> renameFolder(String id, String name) =>
      _do('renameFolder $id $name', null);

  @override
  Future<void> moveFolder(String id, String? parentId) =>
      _do('moveFolder $id $parentId', null);

  @override
  Future<void> deleteFolder(String id) => _do('deleteFolder $id', null);

  @override
  Future<DocDetail> document(String id) => _do(
    'document $id',
    DocDetail(
      doc: doc,
      level: level,
      versions: [
        (
          version: 2,
          name: doc.name,
          size: 40,
          comment: 'Правки',
          author: (name: 'Мария', at: DateTime(2026, 2, 4)),
        ),
        (
          version: 1,
          name: doc.name,
          size: 30,
          comment: '',
          author: (name: 'Мария', at: DateTime(2026, 2, 3)),
        ),
      ],
      activity: [
        for (var i = 0; i < 10; i++)
          (
            action: i == 9 ? 'upload' : 'open',
            detail: '',
            author: (name: 'Мария', at: DateTime(2026, 2, 3)),
          ),
      ],
    ),
  );

  @override
  Future<void> updateDocument(
    String id, {
    String? name,
    String? docType,
    String? description,
  }) => _do('update $id $name $docType $description', null);

  @override
  Future<void> moveDocument(String id, String? folderId) =>
      _do('moveDocument $id $folderId', null);

  @override
  Future<void> checkout(String id) async {
    await _do('checkout $id', null);
    doc = testDoc(id, lockedById: 7, lockedBy: 'Я');
  }

  @override
  Future<void> discardCheckout(String id) async {
    await _do('discard $id', null);
    doc = testDoc(id);
  }

  @override
  Future<void> checkin(
    String id, {
    PickedFile? file,
    String comment = '',
  }) async {
    await _do('checkin $id ${file?.name} "$comment"', null);
    doc = testDoc(id);
  }

  @override
  Future<void> restoreVersion(String id, int version) =>
      _do('restoreVersion $id $version', null);

  @override
  Future<void> deleteDocument(String id) => _do('delete $id', null);

  @override
  Future<List<MatterDoc>> recent() =>
      _do('recent', [testDoc('5', name: 'Недавний.txt')]);

  @override
  Future<DocSearch> search(String query, {FileKind? kind}) =>
      _do('search $query ${kind?.name}', (
        documents: [if (query == 'иск') testDoc('3', name: 'Иск.txt')],
        total: query == 'иск' ? 1 : 0,
      ));

  @override
  Future<FilesFavorites> favorites() => _do(
    'favorites',
    FilesFavorites(
      matters: [matter],
      folders: const [
        (id: 'a', name: 'Письма', matterId: 'm1', matterName: 'Сделка'),
      ],
      documents: [testDoc('2', name: 'Любимый.txt', favorite: true)],
    ),
  );

  @override
  Future<void> favorite(
    FavoriteKind kind,
    String id, {
    required String matterId,
    required bool on,
  }) => _do('favorite ${kind.name} $id $matterId $on', null);

  @override
  Future<List<TrashItem>> trash({bool archived = false}) =>
      _do('trash $archived', archived ? const [] : bin);

  @override
  Future<void> restoreTrash(TrashItem item) =>
      _do('restoreTrash ${item.id}', null);

  @override
  Future<void> purgeTrash(TrashItem item) => _do('purge ${item.id}', null);

  @override
  Future<List<AccessRequest>> requests({bool all = false}) =>
      _do('requests $all', asked);

  @override
  Future<void> requestAccess(String matterId, FileLevel level, String reason) =>
      _do('request $matterId ${level.name} $reason', null);

  @override
  Future<void> decide(String requestId, {FileLevel? level}) async {
    await _do('decide $requestId ${level?.name}', null);
    asked = const [];
  }
}

class FakeContents implements FileContents {
  final calls = <String>[];
  String? error;
  String text = 'Содержимое файла';
  ArchiveView zip = const ArchiveView(
    total: 2,
    size: 5000,
    entries: [
      (index: 0, path: 'папка', folder: true, size: 0, encrypted: false),
      (
        index: 1,
        path: 'папка/внутри.txt',
        folder: false,
        size: 10,
        encrypted: false,
      ),
      (index: 2, path: 'секрет.pdf', folder: false, size: 10, encrypted: true),
    ],
  );

  Future<T> _do<T>(String call, T value) async {
    calls.add(call);
    if (error case final error?) throw ServerException(error);
    return value;
  }

  FileBytes _bytes(String name) =>
      (name: name, bytes: Uint8List.fromList(utf8.encode(text)));

  @override
  Future<FileBytes> content(FileRef file, {bool inline = false}) =>
      _do('content ${file.id} ${file.version} $inline', _bytes(file.name));

  @override
  Future<Uri> link(FileRef file) =>
      _do('link ${file.id}', Uri.parse('https://files.example/${file.id}'));

  @override
  Future<ArchiveView> archive(FileRef file) => _do('archive ${file.id}', zip);

  @override
  Future<FileBytes> entry(FileRef file, ArchiveEntry entry) =>
      _do('entry ${entry.index}', _bytes(entry.path.split('/').last));

  @override
  Future<MailView> mail(FileRef file) => _do(
    'mail ${file.id}',
    const MailView(
      subject: 'Договор',
      from: 'client@example.test',
      text: 'Добрый день',
      attachments: [(index: 0, name: 'скан.txt', size: 12, saved: null)],
    ),
  );

  @override
  Future<FileBytes> attachment(FileRef file, MailAttachment attachment) =>
      _do('attachment ${attachment.index}', _bytes(attachment.name));
}

class FakeUploads implements FileUploads {
  final calls = <String>[];
  final sessions = <UploadSession>[];
  final discarded = <String?>[];
  Completer<UploadResult>? gate;
  Object? error;
  UploadOutcome outcome = UploadOutcome.created;
  void Function(int sent)? progress;

  @override
  Future<UploadResult> upload(
    UploadTarget target,
    PickedFile file,
    UploadSession session, {
    bool allowDuplicate = false,
    void Function(int sent)? onProgress,
  }) async {
    calls.add(
      '${file.name} ${target.matterId} ${target.folderId} '
      '${target.documentId} $allowDuplicate',
    );
    sessions.add(session);
    progress = onProgress;
    if (error case final error?) throw error;
    if (gate case final gate?) return gate.future;
    return (
      outcome: allowDuplicate ? UploadOutcome.created : outcome,
      name: file.name,
    );
  }

  @override
  Future<void> discard(UploadTarget target, UploadSession session) async {
    discarded.add(session.remoteId);
    session
      ..canceled = true
      ..remoteId = null;
  }
}
