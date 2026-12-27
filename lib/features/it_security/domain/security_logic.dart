import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

import 'security_models.dart';

const eventFeedLimit = 500;
const limitMaximum = 100000;
const _topRows = 4;
const _months = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];
const _days = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

final _unsafe = RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F]+');
final _gaps = RegExp(r'[\s_]+');
final _edges = RegExp(r'^[_.]+|_+$');

class GuardFilter extends Equatable {
  const GuardFilter({this.query = '', this.userId, this.status, this.channel});

  final String query;
  final String? userId;
  final GuardStatus? status;
  final GuardChannel? channel;

  int get count => (userId == null ? 0 : 1) + (channel == null ? 0 : 1);

  GuardFilter withQuery(String query) => GuardFilter(
    query: query,
    userId: userId,
    status: status,
    channel: channel,
  );

  GuardFilter withStatus(GuardStatus? status) => GuardFilter(
    query: query,
    userId: userId,
    status: status,
    channel: channel,
  );

  GuardFilter withUser(String? userId) => GuardFilter(
    query: query,
    userId: userId,
    status: status,
    channel: channel,
  );

  @override
  List<Object?> get props => [query, userId, status, channel];
}

bool _has(String query, Iterable<String> parts) {
  final text = query.trim().toLowerCase();
  return text.isEmpty || parts.any((part) => part.toLowerCase().contains(text));
}

List<GuardUser> guardUsers(List<GuardEvent> events) =>
    {for (final event in events) event.user}.toList();

GuardUser? guardUser(List<GuardUser> users, String? id) =>
    users.where((user) => user.id == id).firstOrNull;

List<GuardEvent> newestFirst(List<GuardEvent> events) {
  final sorted = [...events];
  final order = {for (final (i, event) in events.indexed) event.id: i};
  return sorted..sort((a, b) {
    final (first, second) = (a.at, b.at);
    final result = first == null || second == null
        ? (first == null ? 1 : 0) - (second == null ? 1 : 0)
        : second.compareTo(first);
    return result != 0 ? result : order[a.id]!.compareTo(order[b.id]!);
  });
}

List<GuardEvent> guardEvents(List<GuardEvent> events, GuardFilter filter) => [
  for (final event in events)
    if ((filter.status == null || event.status == filter.status) &&
        (filter.channel == null || event.channel == filter.channel) &&
        (filter.userId == null || event.user.id == filter.userId) &&
        _has(filter.query, [
          event.name,
          event.folder,
          event.target,
          event.process,
          event.user.fullName,
        ]))
      event,
];

Map<GuardStatus?, int> statusCounts(
  List<GuardEvent> events,
  GuardFilter filter,
) {
  final rows = guardEvents(events, filter.withStatus(null));
  return {
    null: rows.length,
    for (final status in GuardStatus.values)
      status: rows.where((event) => event.status == status).length,
  };
}

typedef GuardStats = ({int events, int blocked, int actions, int files});

GuardStats guardStats(List<GuardEvent> events) => (
  events: events.length,
  blocked: events.where((event) => event.blocked).length,
  actions: events.where((event) => event.status == GuardStatus.logged).length,
  files: _files(events).length,
);

Set<(String, String)> _files(List<GuardEvent> events) => {
  for (final event in events)
    if (event.kind != GuardKind.clip) (event.user.id, event.name),
};

DateTime? _day(DateTime? at) =>
    at == null ? null : DateTime(at.year, at.month, at.day);

String monthLabel(DateTime? date) =>
    date == null ? 'Без даты' : '${_months[date.month - 1]} ${date.year}';

String dayLabel(DateTime? date, DateTime now) {
  if (date == null) return 'Без даты';
  final text = '${date.day} ${_days[date.month - 1]}';
  final day = _day(date);
  if (day == _day(now)) return 'Сегодня, $text';
  if (day == DateTime(now.year, now.month, now.day - 1)) return 'Вчера, $text';
  return date.year == now.year ? text : '$text ${date.year}';
}

class GuardDay extends Equatable {
  const GuardDay({required this.day, required this.events});

  final DateTime? day;
  final List<GuardEvent> events;

  int get blocked => events.where((event) => event.blocked).length;

  @override
  List<Object?> get props => [day, events];
}

List<GuardDay> guardDays(List<GuardEvent> events) {
  final days = <DateTime?, List<GuardEvent>>{};
  for (final event in events) {
    days.putIfAbsent(_day(event.at), () => []).add(event);
  }
  return [
    for (final MapEntry(:key, :value) in days.entries)
      GuardDay(day: key, events: value),
  ];
}

class GuardFileSummary extends Equatable {
  const GuardFileSummary({
    required this.last,
    required this.blocked,
    required this.copies,
    required this.edits,
    required this.total,
  });

  final GuardEvent last;
  final int blocked;
  final int copies;
  final int edits;
  final int total;

  @override
  List<Object?> get props => [last, blocked, copies, edits, total];
}

GuardFileSummary _summary(List<GuardEvent> events) => GuardFileSummary(
  last: events.first,
  blocked: events.where((event) => event.blockedSend).length,
  copies: events.where((event) => event.kind == GuardKind.copy).length,
  edits: events.where((event) => event.kind == GuardKind.edit).length,
  total: events.length,
);

List<GuardFileSummary> guardFiles(List<GuardEvent> events) {
  final files = <(String, String), List<GuardEvent>>{};
  for (final event in events) {
    if (event.kind == GuardKind.clip) continue;
    files.putIfAbsent((event.user.id, event.name), () => []).add(event);
  }
  return [for (final rows in files.values) _summary(rows)];
}

class GuardHistory extends Equatable {
  const GuardHistory({
    required this.events,
    required this.summary,
    required this.targets,
  });

  final List<GuardEvent> events;
  final GuardFileSummary summary;
  final List<GuardRank> targets;

  @override
  List<Object?> get props => [events, summary, targets];
}

GuardHistory guardHistory(List<GuardEvent> events, GuardEvent selected) {
  final same = [
    if (selected.kind != GuardKind.clip)
      for (final event in events)
        if (event.name == selected.name &&
            event.user == selected.user &&
            event.kind != GuardKind.clip)
          event,
  ];
  final rows = same.isEmpty ? [selected] : same;
  return GuardHistory(
    events: rows,
    summary: _summary(rows),
    targets: _ranked(
      rows
          .where((event) => event.blockedSend)
          .map(
            (event) =>
                event.target.isEmpty ? 'получатель не определён' : event.target,
          ),
    ),
  );
}

class GuardPerson extends Equatable {
  const GuardPerson({
    required this.user,
    required this.events,
    required this.blocked,
    required this.files,
    this.last,
  });

  final GuardUser user;
  final int events;
  final int blocked;
  final int files;
  final DateTime? last;

  @override
  List<Object?> get props => [user, events, blocked, files, last];
}

List<GuardPerson> guardPeople(List<GuardEvent> events, GuardFilter filter) {
  final scope = guardEvents(
    events,
    GuardFilter(status: filter.status, channel: filter.channel),
  );
  final own = <GuardUser, List<GuardEvent>>{
    for (final user in guardUsers(events))
      if (_has(filter.query, [user.login, user.host])) user: [],
  };
  for (final event in scope) {
    own[event.user]?.add(event);
  }
  return [
    for (final MapEntry(key: user, value: rows) in own.entries)
      GuardPerson(
        user: user,
        events: rows.length,
        blocked: rows.where((event) => event.blocked).length,
        files: _files(rows).length,
        last: rows.firstOrNull?.at,
      ),
  ]..sort((a, b) {
    final order = b.blocked.compareTo(a.blocked);
    return order != 0 ? order : b.events.compareTo(a.events);
  });
}

typedef GuardRank = ({String label, int count});

List<GuardRank> _ranked(Iterable<String> labels) {
  final counts = <String, int>{};
  for (final label in labels) {
    if (label.isNotEmpty) counts[label] = (counts[label] ?? 0) + 1;
  }
  return [
    for (final MapEntry(:key, :value) in counts.entries)
      (label: key, count: value),
  ]..sort((a, b) => b.count.compareTo(a.count));
}

class GuardUserReport extends Equatable {
  const GuardUserReport({
    required this.user,
    required this.days,
    required this.targets,
    required this.files,
  });

  final GuardUser user;
  final List<GuardRank> days;
  final List<GuardRank> targets;
  final List<GuardRank> files;

  @override
  List<Object?> get props => [user, days, targets, files];
}

final _shortDay = DateFormat('dd.MM');

GuardUserReport guardUserReport(
  List<GuardEvent> events,
  GuardUser user,
  GuardFilter filter,
) {
  final sent = guardEvents(
    events,
    GuardFilter(
      status: filter.status,
      channel: filter.channel,
      userId: user.id,
    ),
  ).where((event) => event.blockedSend).toList();
  return GuardUserReport(
    user: user,
    days: [
      for (final day in guardDays(sent))
        (
          label: day.day == null ? 'Без даты' : _shortDay.format(day.day!),
          count: day.events.length,
        ),
    ],
    targets: _ranked(sent.map((event) => event.target)).take(_topRows).toList(),
    files: _ranked(sent.map((event) => event.name)).take(_topRows).toList(),
  );
}

String eventTitle(GuardEvent event) => switch (event.kind) {
  GuardKind.send =>
    event.blocked ? 'Отправка заблокирована' : 'Отправка разрешена',
  GuardKind.clip =>
    event.blocked ? 'Буфер обмена заблокирован' : 'Буфер обмена',
  GuardKind.copy => 'Файл скопирован',
  GuardKind.edit => 'Документ изменён',
  GuardKind.created => 'Файл создан',
  GuardKind.open => 'Подключение',
  GuardKind.access => event.note.isEmpty ? 'Доступ изменён' : event.note,
};

String eventDetail(GuardEvent event) {
  if (event.note.isNotEmpty && event.kind != GuardKind.access) {
    return event.note;
  }
  return switch (event.kind) {
    GuardKind.send || GuardKind.clip || GuardKind.access =>
      event.target.isEmpty
          ? 'Получатель не определён'
          : 'куда: ${event.target}',
    _ => event.folder.isEmpty ? event.process : event.folder,
  };
}

int? sharedLimit(List<GuardLimit> limits) => userLimit(limits, null);

int? userLimit(List<GuardLimit> limits, GuardUser? user) =>
    limits.where((limit) => limit.matches(user)).firstOrNull?.megabytes;

typedef LimitInput = ({int? megabytes, String? error});

LimitInput parseLimit(String text) {
  final value = text.trim();
  if (value.isEmpty) return (megabytes: null, error: null);
  final number = int.tryParse(value);
  return number == null || number < 0 || number > limitMaximum
      ? (
          megabytes: null,
          error: 'Введите целое число от 0 до $limitMaximum или очистите поле',
        )
      : (megabytes: number, error: null);
}

List<StoredFile> storedFiles(List<StoredFile> files, GuardFilter filter) => [
  for (final file in files)
    if ((filter.userId == null ||
            (file.users.isEmpty ? [file.user] : file.users).any(
              (user) => user.id == filter.userId,
            )) &&
        _has(filter.query, [
          file.name,
          file.user.fullName,
          for (final user in file.users) user.fullName,
        ]))
      file,
];

int storedBytes(List<StoredFile> files) =>
    files.fold(0, (sum, file) => sum + file.size);

class StoredMonth extends Equatable {
  const StoredMonth({required this.month, required this.files});

  final DateTime? month;
  final List<StoredFile> files;

  @override
  List<Object?> get props => [month, files];
}

List<StoredMonth> storedMonths(List<StoredFile> files) {
  final sorted = [...files]
    ..sort(
      (a, b) => (b.at?.millisecondsSinceEpoch ?? 0).compareTo(
        a.at?.millisecondsSinceEpoch ?? 0,
      ),
    );
  final months = <DateTime?, List<StoredFile>>{};
  for (final file in sorted) {
    final at = file.at;
    months
        .putIfAbsent(at == null ? null : DateTime(at.year, at.month), () => [])
        .add(file);
  }
  return [
    for (final MapEntry(:key, :value) in months.entries)
      StoredMonth(month: key, files: value),
  ];
}

String safeName(String name, {String fallback = 'file'}) {
  final clean = name.replaceAll(_unsafe, '_').replaceAll(_edges, '').trim();
  if (clean.isEmpty) return fallback;
  if (clean.length <= 120) return clean;
  final dot = clean.lastIndexOf('.');
  final extension = dot > 0 && clean.length - dot <= 10
      ? clean.substring(dot)
      : '';
  return '${clean.substring(0, 120 - extension.length)}$extension';
}

typedef ReportBlock = ({String heading, List<String> lines});

class SecurityReport extends Equatable {
  const SecurityReport({required this.fileName, required this.blocks});

  final String fileName;
  final List<ReportBlock> blocks;

  @override
  List<Object?> get props => [fileName, blocks];
}

final _fullDay = DateFormat('dd.MM.yyyy');
final _moment = DateFormat('dd.MM.yyyy HH:mm:ss');

String momentLabel(DateTime? at) =>
    at == null ? 'Время неизвестно' : _moment.format(at);

String periodLabel(List<GuardEvent> events) {
  final dates = [for (final event in events) ?event.at]..sort();
  if (dates.isEmpty) return '';
  final first = _fullDay.format(dates.first);
  final last = _fullDay.format(dates.last);
  return first == last ? first : '$first – $last';
}

String _facts(Iterable<String> facts) =>
    facts.where((fact) => fact.isNotEmpty).join(' · ');

SecurityReport securityReport(
  List<GuardEvent> events,
  GuardFilter filter,
  DateTime now,
) {
  final list = guardEvents(events, filter);
  final user = guardUser(guardUsers(events), filter.userId);
  final stats = guardStats(list);
  final period = periodLabel(list);
  final report = user == null ? null : guardUserReport(events, user, filter);

  ReportBlock block(String heading, Iterable<String> lines, String empty) =>
      (heading: heading, lines: lines.isEmpty ? [empty] : lines.toList());

  List<String> ranks(List<GuardRank> rows) => [
    for (final row in rows) '${row.label} — ${row.count}',
  ];

  return SecurityReport(
    fileName:
        'Отчет_${safeName(user?.login ?? 'все', fallback: 'все').replaceAll(_gaps, '_')}'
        '_${_fullDay.format(now)}.pdf',
    blocks: [
      block('Сводка', [
        user == null ? 'Все пользователи' : 'Пользователь: ${user.fullName}',
        if (period.isNotEmpty) 'Период: $period',
        if (filter.status case final status?) 'Статус: ${status.filterLabel}',
        if (filter.channel case final channel?) 'Канал: ${channel.label}',
        if (filter.query.trim().isNotEmpty) 'Поиск: ${filter.query.trim()}',
        'Событий: ${stats.events} · Заблокировано: ${stats.blocked} · '
            'Действий с файлами: ${stats.actions} · '
            'Затронуто файлов: ${stats.files}',
        if (events.length >= eventFeedLimit)
          'В отчёт вошли последние $eventFeedLimit событий журнала',
      ], ''),
      if (report != null) ...[
        block('Блокировки по дням', ranks(report.days), 'Нет данных'),
        block(
          'Куда чаще всего пытался отправить',
          ranks(report.targets),
          'Нет данных',
        ),
        block('Чаще всего в блокировках', ranks(report.files), 'Нет данных'),
      ],
      block('Файлы', [
        for (final file in guardFiles(list))
          _facts([
            file.last.name,
            if (user == null) file.last.user.fullName,
            'блокировок ${file.blocked}',
            'всего ${file.total}',
          ]),
      ], 'Нет записей'),
      block('События', [
        for (final event in list)
          _facts([
            momentLabel(event.at),
            if (user == null) event.user.fullName,
            event.status.label,
            event.name,
            event.folder,
            event.kind.label,
            event.target,
            event.process,
          ]),
      ], 'Нет записей'),
    ],
  );
}
