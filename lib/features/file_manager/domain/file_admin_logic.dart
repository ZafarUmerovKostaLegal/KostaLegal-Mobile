import 'package:intl/intl.dart';

import 'file_admin_models.dart';
import 'file_logic.dart';
import 'file_models.dart';

const int auditPageSize = 100;

enum AuditGroup {
  all('Все', {}),
  files('Загрузки', {'upload', 'version', 'checkin', 'attachment_save'}),
  views('Просмотры', {'open', 'download'}),
  edits('Изменения', {
    'checkout',
    'discard',
    'rename',
    'properties',
    'move',
    'folder_create',
    'folder_rename',
    'folder_move',
  }),
  removals('Удаление', {
    'delete',
    'restore',
    'purge',
    'erase',
    'folder_delete',
  }),
  access('Доступ', {
    'acl_set',
    'acl_remove',
    'folder_acl_set',
    'folder_acl_remove',
    'folder_inherit',
    'doc_acl_set',
    'doc_acl_remove',
    'doc_restrict',
    'request_create',
    'request_approve',
    'request_reject',
  }),
  denied('Отказы', {'denied'});

  const AuditGroup(this.label, this.actions);

  final String label;
  final Set<String> actions;

  static AuditGroup of(String action) => values.firstWhere(
    (group) => group.actions.contains(action),
    orElse: () => all,
  );
}

const matterJournalActions = {
  'acl_set',
  'acl_remove',
  'folder_acl_set',
  'folder_acl_remove',
  'folder_inherit',
  'request_create',
  'request_approve',
  'request_reject',
  'denied',
};

const auditActions = {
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
  'purge': 'Убрано из корзины (сохранено в архиве)',
  'erase': 'Удалено навсегда',
  'attachment_save': 'Вложение сохранено в дело',
  'folder_create': 'Новая папка',
  'folder_rename': 'Папка переименована',
  'folder_move': 'Папка перемещена',
  'folder_delete': 'Папка в корзину',
  'provision': 'Дело создано по шаблону',
  'acl_set': 'Права изменены',
  'acl_remove': 'Правило удалено',
  'folder_acl_set': 'Доступ к папке изменён',
  'folder_acl_remove': 'Правило папки удалено',
  'folder_inherit': 'Наследование доступа папки',
  'doc_acl_set': 'Доступ к файлу изменён',
  'doc_acl_remove': 'Правило файла удалено',
  'doc_restrict': 'Конфиденциальность файла',
  'request_create': 'Запрос доступа',
  'request_approve': 'Запрос одобрен',
  'request_reject': 'Запрос отклонён',
  'template_update': 'Шаблон изменён',
  'monitoring_unlock': 'Вход в мониторинг',
  'denied': 'Отказ в доступе',
};

String auditLabel(String action) => auditActions[action] ?? 'Изменение';

String dayTitle(DateTime day, DateTime now) {
  final date = DateTime(day.year, day.month, day.day);
  final today = DateTime(now.year, now.month, now.day);
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  return switch (days) {
    0 => 'Сегодня',
    1 => 'Вчера',
    _ => DateFormat(
      date.year == today.year ? 'd MMMM, EEEE' : 'd MMMM y',
      'ru',
    ).format(date),
  };
}

List<({DateTime? day, List<AuditEvent> events})> auditDays(
  List<AuditEvent> events,
) {
  final days = <({DateTime? day, List<AuditEvent> events})>[];
  for (final event in events) {
    final at = event.at;
    final day = at == null ? null : DateTime(at.year, at.month, at.day);
    if (days.isEmpty || days.last.day != day) days.add((day: day, events: []));
    days.last.events.add(event);
  }
  return days;
}

String _csvCell(String text) =>
    RegExp('[",;\n]').hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;

String auditCsv(List<AuditEvent> events) {
  final format = DateFormat('dd.MM.yyyy HH:mm:ss');
  final rows = [
    ['Когда', 'Сотрудник', 'Действие', 'Дело', 'Объект', 'Детали'],
    for (final event in events)
      [
        event.at == null ? '' : format.format(event.at!),
        event.userName,
        auditLabel(event.action),
        event.matterName,
        event.targetName,
        event.detail,
      ],
  ];
  return '\ufeff${rows.map((row) => row.map(_csvCell).join(';')).join('\n')}';
}

int compareVersions(String a, String b) {
  List<int> parts(String text) => [
    for (final part in text.split('.'))
      int.tryParse(RegExp(r'^\d+').stringMatch(part.trim()) ?? '') ?? 0,
  ];
  final left = parts(a);
  final right = parts(b);
  for (var i = 0; i < left.length || i < right.length; i++) {
    final order = (i < left.length ? left[i] : 0).compareTo(
      i < right.length ? right[i] : 0,
    );
    if (order != 0) return order;
  }
  return 0;
}

const _ssoProblems = {'failed', 'unsupported', 'consent'};

const addinHosts = {
  'outlook': 'Outlook',
  'word': 'Word',
  'excel': 'Excel',
  'powerpoint': 'PowerPoint',
};

const addinPlatforms = {
  'windows': 'Windows',
  'mac': 'Mac',
  'web': 'Браузер',
  'ios': 'iPhone / iPad',
  'android': 'Android',
};

const addinSignIns = {
  'sso': 'Единый вход Office',
  'cookie': 'Сессия Hub',
  'token': 'Сохранённая сессия',
  'dialog': 'Окно входа',
};

const addinSso = {
  'ok': 'работает',
  'unsupported': 'Office не поддерживает',
  'failed': 'ошибка',
  'consent': 'нужно подтверждение',
};

class AddinPerson {
  const AddinPerson({
    required this.id,
    required this.name,
    required this.installs,
    required this.online,
    required this.problem,
    required this.outdated,
    this.lastSeen,
  });

  final int id;
  final String name;
  final List<AddinInstall> installs;
  final bool online;
  final bool problem;
  final bool outdated;
  final DateTime? lastSeen;
}

enum AddinFilter {
  all('Все'),
  online('В сети'),
  problems('Проблемы со входом'),
  outdated('Старая версия');

  const AddinFilter(this.label);

  final String label;

  bool accepts(AddinPerson person) => switch (this) {
    all => true,
    online => person.online,
    problems => person.problem,
    outdated => person.outdated,
  };
}

String latestAddin(List<AddinInstall> installs) {
  final versions = [
    for (final install in installs)
      if (install.version.isNotEmpty) install.version,
  ]..sort(compareVersions);
  return versions.lastOrNull ?? '';
}

List<AddinPerson> addinPeople(List<AddinInstall> installs) {
  final latest = latestAddin(installs);
  final byUser = <int, List<AddinInstall>>{};
  for (final install in installs) {
    (byUser[install.userId] ??= []).add(install);
  }
  return [
    for (final MapEntry(key: id, value: rows) in byUser.entries)
      AddinPerson(
        id: id,
        name:
            rows
                .map((row) => row.userName)
                .where((name) => name.isNotEmpty)
                .firstOrNull ??
            'Сотрудник $id',
        installs: rows,
        online: rows.any((row) => row.online),
        problem: rows.any((row) => _ssoProblems.contains(row.sso)),
        outdated: rows.any(
          (row) =>
              row.version.isNotEmpty &&
              compareVersions(row.version, latest) < 0,
        ),
        lastSeen: rows
            .map((row) => row.lastSeen)
            .nonNulls
            .fold<DateTime?>(
              null,
              (last, at) => last == null || at.isAfter(last) ? at : last,
            ),
      ),
  ]..sort((a, b) {
    if (a.online != b.online) return a.online ? -1 : 1;
    return (b.lastSeen?.millisecondsSinceEpoch ?? 0).compareTo(
      a.lastSeen?.millisecondsSinceEpoch ?? 0,
    );
  });
}

const _commonDomains = {
  'kostalegal.com',
  'gmail.com',
  'googlemail.com',
  'outlook.com',
  'hotmail.com',
  'live.com',
  'msn.com',
  'icloud.com',
  'me.com',
  'yahoo.com',
  'aol.com',
  'proton.me',
  'protonmail.com',
  'mail.ru',
  'inbox.ru',
  'list.ru',
  'bk.ru',
  'yandex.ru',
  'ya.ru',
  'yandex.com',
  'rambler.ru',
};

String? suggestedDomain(String match) {
  final value = match.trim().toLowerCase();
  final at = value.lastIndexOf('@');
  if (at <= 0) return null;
  final domain = value.substring(at + 1);
  return !domain.contains('.') ||
          domain.endsWith('.') ||
          _commonDomains.contains(domain)
      ? null
      : domain;
}

String mailMatchLabel(String match) {
  final value = match.trim();
  if (value.isEmpty) return 'Любой отправитель';
  if (value.startsWith('@')) return 'Все из $value';
  return value.contains('@') ? value : 'Все из @$value';
}

List<String> mailWords(String subject) => [
  for (final part in subject.split(RegExp(r'[,;\n]+')))
    if (part.trim().isNotEmpty) part.trim(),
];

const defaultMailFolder = 'Correspondence / Emails';

List<FilesMatter> mailMatters(
  FilesDirectory directory, {
  required bool shared,
  String? selected,
}) =>
    [
      for (final client in directory.clients)
        for (final matter in client.matters)
          if (!matter.closed &&
              matter.level.canEdit &&
              (matter.mine || shared || matter.id == selected))
            matter,
    ]..sort(
      (a, b) => compareFileNames('${a.code} ${a.name}', '${b.code} ${b.name}'),
    );

List<String> templateFolders(String text) {
  final seen = <String>{};
  return [
    for (final line in text.split('\n'))
      if ([
            for (final part in line.split('/'))
              if (part.trim().isNotEmpty) part.trim(),
          ].join('/')
          case final path when path.isNotEmpty && seen.add(path.toLowerCase()))
        path,
  ];
}

final _nameDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?=[\s_.-]|$)');

DateTime? documentDay(MatterDoc doc) {
  final match = _nameDate.firstMatch(doc.name);
  if (match != null) {
    return DateTime(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  }
  final at = doc.created.at;
  return at == null ? null : DateTime(at.year, at.month, at.day);
}

enum DocDates {
  all('Все даты'),
  today('Сегодня'),
  week('7 дней'),
  month('30 дней'),
  thisMonth('Этот месяц'),
  custom('Период');

  const DocDates(this.label);

  final String label;

  DayRange? range(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    DateTime back(int days) => DateTime(now.year, now.month, now.day - days);
    return switch (this) {
      DocDates.today => (from: today, to: today),
      week => (from: back(6), to: today),
      month => (from: back(29), to: today),
      thisMonth => (from: DateTime(now.year, now.month), to: today),
      all || custom => null,
    };
  }
}

typedef DayRange = ({DateTime from, DateTime to});

bool inDays(DateTime? day, DayRange? range) =>
    range == null ||
    day != null && !day.isBefore(range.from) && !day.isAfter(range.to);

bool isMailName(String name) =>
    RegExp(r'\.(eml|msg)$', caseSensitive: false).hasMatch(name);

class DocFilter {
  const DocFilter({
    this.dates = DocDates.all,
    this.days,
    this.author,
    this.kind,
  });

  final DocDates dates;
  final DayRange? days;
  final String? author;
  final FileKind? kind;

  int get count => [
    dates != DocDates.all,
    author != null,
    kind != null,
  ].where((on) => on).length;

  bool accepts(MatterDoc doc, DateTime now) =>
      inDays(
        documentDay(doc),
        dates == DocDates.custom ? days : dates.range(now),
      ) &&
      (author == null || doc.created.name == author) &&
      (kind == null || doc.kind == kind);
}

bool canOrganizeMail(MatterView view) {
  if (!view.matter.level.canEdit) return false;
  final folder = view.folders
      .where((folder) => folder.id == view.folderId)
      .firstOrNull;
  final parent = view.folders
      .where((row) => row.id == folder?.parentId)
      .firstOrNull;
  return folder?.name.trim().toLowerCase() == 'emails' &&
      parent?.name.trim().toLowerCase() == 'correspondence' &&
      view.documents.any((doc) => isMailName(doc.name));
}
