import 'file_models.dart';

const int fileMemoryLimit = 40 * 1024 * 1024;
const int fileTextLimit = 2 * 1024 * 1024;
const int fileUploadLimit = 2 * 1024 * 1024 * 1024;
const int fileNameLimit = 300;
const int diskSelectionLimit = 500;

const fileDocTypes = {
  'agreement': 'Договор',
  'correspondence': 'Переписка',
  'pleading': 'Процессуальный документ',
  'memo': 'Меморандум',
  'corporate': 'Корпоративный документ',
  'poa': 'Доверенность',
  'evidence': 'Доказательство',
  'invoice': 'Счёт',
  'other': 'Другое',
};

const _events = {
  'upload': 'Загрузка',
  'version': 'Новая версия',
  'open': 'Просмотр',
  'download': 'Скачивание',
  'checkout': 'Взят на редактирование',
  'checkin': 'Возвращён',
  'discard': 'Отмена взятия',
  'rename': 'Переименование',
  'properties': 'Свойства',
  'move': 'Перемещение',
  'delete': 'В корзину',
  'restore': 'Восстановление',
  'purge': 'Убран из корзины',
  'attachment_save': 'Вложение сохранено в дело',
  'doc_acl_set': 'Доступ к файлу изменён',
  'doc_acl_remove': 'Правило файла удалено',
  'doc_restrict': 'Конфиденциальность файла',
  'denied': 'Отказ в доступе',
};

String fileEventLabel(String action) => _events[action] ?? 'Изменение';

const _kinds = {
  FileKind.pdf: {'pdf'},
  FileKind.image: {'png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'heic'},
  FileKind.doc: {'doc', 'docx', 'rtf', 'odt'},
  FileKind.sheet: {'xls', 'xlsx', 'csv', 'ods'},
  FileKind.slides: {'ppt', 'pptx'},
  FileKind.email: {'msg', 'eml'},
  FileKind.archive: {'zip', 'rar', '7z'},
  FileKind.text: {
    'txt',
    'md',
    'log',
    'json',
    'xml',
    'html',
    'htm',
    'sql',
    'ini',
    'cfg',
    'yml',
    'yaml',
    'rdp',
  },
};

String fileExtension(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

FileKind fileKindOf(String name) {
  final extension = fileExtension(name);
  return _kinds.entries
          .where((row) => row.value.contains(extension))
          .firstOrNull
          ?.key ??
      FileKind.file;
}

enum FilePreview { bytes, office, text, archive, mail, none }

FilePreview filePreviewOf(String name, int size) {
  final preview = switch (fileExtension(name)) {
    'docx' || 'xlsx' || 'pptx' => FilePreview.office,
    'csv' => FilePreview.text,
    'zip' => FilePreview.archive,
    'eml' => FilePreview.mail,
    _ => switch (fileKindOf(name)) {
      FileKind.pdf || FileKind.image => FilePreview.bytes,
      FileKind.text => FilePreview.text,
      _ => FilePreview.none,
    },
  };
  return switch (preview) {
    FilePreview.text when size > fileTextLimit => FilePreview.none,
    FilePreview.bytes ||
    FilePreview.office when size > fileMemoryLimit => FilePreview.none,
    _ => preview,
  };
}

String fileSizeLabel(int bytes) {
  if (bytes <= 0) return '0 Б';
  const units = ['Б', 'КБ', 'МБ', 'ГБ', 'ТБ'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = value.toStringAsFixed(unit == 0 || value >= 100 ? 0 : 1);
  final short = text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  return '${short.replaceAll('.', ',')} ${units[unit]}';
}

final _chars = RegExp(r'[\\/:*?"<>|]');
final _pathChars = RegExp(r'[:*?"<>|]');

String? diskNameProblem(String name, {bool path = false}) {
  final text = name.trim();
  if (text.isEmpty ||
      (path && text.split('/').every((p) => p.trim().isEmpty))) {
    return 'Введите название';
  }
  if ((path ? _pathChars : _chars).hasMatch(text)) {
    return path
        ? r'Имя не может содержать символы : * ? " < > |'
        : r'Имя не может содержать символы \ / : * ? " < > |';
  }
  return text.length > fileNameLimit ? 'Слишком длинное название' : null;
}

String? uploadProblem(int size) => size <= 0
    ? 'Файл пустой'
    : size > fileUploadLimit
    ? 'Файл больше 2 ГБ'
    : null;

final _numbers = RegExp(r'\d+|\D+');

int compareFileNames(String a, String b) {
  final left = _numbers.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final right = _numbers.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < left.length && i < right.length; i++) {
    final x = BigInt.tryParse(left[i]);
    final y = BigInt.tryParse(right[i]);
    final order = x != null && y != null
        ? x.compareTo(y)
        : left[i].compareTo(right[i]);
    if (order != 0) return order;
  }
  final order = left.length.compareTo(right.length);
  return order != 0 ? order : a.compareTo(b);
}

int _dates(DateTime? a, DateTime? b) =>
    (a?.millisecondsSinceEpoch ?? 0).compareTo(b?.millisecondsSinceEpoch ?? 0);

List<DiskItem> sortDisk(
  List<DiskItem> items,
  FileSort sort, {
  bool descending = false,
}) {
  int order(DiskItem a, DiskItem b) => switch (sort) {
    FileSort.name => 0,
    FileSort.date => _dates(a.updatedAt, b.updatedAt),
    FileSort.type => a.kind.index.compareTo(b.kind.index),
    FileSort.size => (a.folder ? a.count ?? 0 : a.size).compareTo(
      b.folder ? b.count ?? 0 : b.size,
    ),
  };
  return [...items]..sort((a, b) {
    if (a.folder != b.folder) return a.folder ? -1 : 1;
    final main = order(a, b);
    final result = main != 0 ? main : compareFileNames(a.name, b.name);
    return descending ? -result : result;
  });
}

List<MatterDoc> sortDocs(
  List<MatterDoc> docs,
  FileSort sort, {
  bool descending = false,
}) {
  int order(MatterDoc a, MatterDoc b) => switch (sort) {
    FileSort.name => 0,
    FileSort.date => _dates(a.updated.at, b.updated.at),
    FileSort.type => a.kind.index.compareTo(b.kind.index),
    FileSort.size => a.size.compareTo(b.size),
  };
  return [...docs]..sort((a, b) {
    final main = order(a, b);
    final result = main != 0 ? main : compareFileNames(a.name, b.name);
    return descending ? -result : result;
  });
}

bool fileMatches(String text, String query) {
  final body = text.toLowerCase().replaceAll('ё', 'е');
  return query
      .toLowerCase()
      .replaceAll('ё', 'е')
      .split(RegExp(r'\s+'))
      .every(body.contains);
}

typedef FolderPlace = ({String? id, String label});

List<FolderPlace> folderPlaces(
  List<FolderNode> folders, {
  required String root,
  Set<String> without = const {},
}) {
  final byId = {for (final folder in folders) folder.id: folder};
  final places = <FolderPlace>[(id: null, label: root)];
  for (final folder in folders) {
    final names = <String>[];
    final seen = <String>{};
    FolderNode? current = folder;
    var skip = false;
    while (current != null && seen.add(current.id)) {
      if (without.contains(current.id)) skip = true;
      names.insert(0, current.name);
      current = byId[current.parentId];
    }
    if (!skip) places.add((id: folder.id, label: names.join(' / ')));
  }
  return places..sort((a, b) {
    if (a.id == null || b.id == null) return a.id == null ? -1 : 1;
    return compareFileNames(a.label, b.label);
  });
}

List<FolderNode> foldersIn(List<FolderNode> folders, String? parentId) {
  final known = {for (final folder in folders) folder.id};
  return [
    for (final folder in folders)
      if (folder.parentId == parentId ||
          (parentId == null && !known.contains(folder.parentId)))
        folder,
  ]..sort((a, b) => compareFileNames(a.name, b.name));
}

String crumbsLabel(List<Crumb> path, {String root = 'Диск'}) =>
    [root, for (final crumb in path) crumb.name].join(' / ');

typedef DocRights = ({
  bool edit,
  bool save,
  bool checkout,
  bool release,
  bool lockedByOther,
});

DocRights docRights(
  DocDetail detail, {
  required int userId,
  bool manager = false,
}) {
  final doc = detail.doc;
  final locked = doc.lockedById != null;
  final other = locked && doc.lockedById != userId;
  final editable = detail.level.canEdit && !doc.readOnly;
  final free = !other || manager;
  return (
    edit: editable && free,
    save: detail.level.canManage,
    checkout: editable && !locked && doc.kind != FileKind.email,
    release: editable && locked && free,
    lockedByOther: other,
  );
}

List<FilesClient> visibleClients(
  FilesDirectory directory, {
  required bool mine,
  bool favorites = false,
  String query = '',
}) {
  final text = query.trim();
  bool shown(FilesClient client, FilesMatter matter) =>
      matter.level != FileLevel.none &&
      matter.level != FileLevel.deny &&
      (!mine || matter.mine) &&
      (!favorites || matter.favorite || client.favorite) &&
      (text.isEmpty ||
          fileMatches('${client.name} ${matter.name} ${matter.code}', text));
  final clients = <FilesClient>[];
  for (final client in directory.clients) {
    final matters = [
      for (final matter in client.matters)
        if (shown(client, matter)) matter,
    ];
    if (matters.isEmpty) continue;
    matters.sort((a, b) {
      if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
      if (a.closed != b.closed) return a.closed ? 1 : -1;
      return compareFileNames(a.name, b.name);
    });
    clients.add(
      FilesClient(
        id: client.id,
        name: client.name,
        archived: client.archived,
        favorite: client.favorite,
        matters: matters,
      ),
    );
  }
  return clients..sort((a, b) {
    if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
    if (a.archived != b.archived) return a.archived ? 1 : -1;
    return compareFileNames(a.name, b.name);
  });
}
