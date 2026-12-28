import '../domain/hub_layout.dart';
import '../domain/hub_models.dart';

Map<Object?, Object?> hubMap(Object? raw) => raw is Map ? raw : const {};

List<Object?> hubRows(Object? raw) => raw is List ? raw : const [];

String _text(Object? raw) => raw is String ? raw.trim() : '';

int? _int(Object? raw) => raw is num ? raw.toInt() : null;

int _count(Object? raw) => _int(raw) ?? 0;

DateTime? _day(Object? raw) => DateTime.tryParse(_text(raw));

DateTime? _time(Object? raw) => DateTime.tryParse(_text(raw))?.toLocal();

HubPerson? _person(Object? raw, {String idKey = 'id'}) {
  final row = hubMap(raw);
  final id = _int(row[idKey]);
  if (id == null || id <= 0) return null;
  final email = _text(row['email']);
  final name = [
    row['name'],
    row['displayName'],
    row['display_name'],
  ].map(_text).where((text) => text.isNotEmpty).firstOrNull;
  return HubPerson(
    id: id,
    name: name ?? email,
    email: email,
    code: _text(row['code']),
    lead: row['lead'] == true,
  );
}

List<HubPerson> parseHubPeople(Object? raw) => [
  for (final row in hubRows(raw is Map ? raw['items'] : raw)) ?_person(row),
];

HubTask? parseHubTask(Object? raw) {
  final row = hubMap(raw);
  final id = _text(row['id']);
  final title = _text(row['title']);
  if (id.isEmpty || title.isEmpty) return null;
  final assignees = [
    for (final person in hubRows(row['assignees']))
      ?_person(person, idKey: 'userId'),
  ];
  final main = _int(row['assigneeUserId']);
  final reviewers = [
    for (final person in hubRows(row['reviewers']).map(hubMap))
      if (_int(person['userId']) case final user?)
        HubReviewer(user, approved: person['approved'] == true),
  ];
  final reviewer = _int(row['reviewerUserId']);
  return HubTask(
    id: id,
    title: title,
    status: _text(row['status']),
    boardColumn: _text(row['boardColumn']),
    priority:
        HubPriority.values.asNameMap()[_text(row['priority'])] ??
        HubPriority.normal,
    projectId: _text(row['projectId']),
    project: _text(row['projectLabel']),
    instructions: _text(row['instructions']),
    assignees: assignees.isNotEmpty || main == null
        ? assignees
        : [
            HubPerson(
              id: main,
              name: _text(row['assigneeName']),
              code: _text(row['assigneeCode']),
            ),
          ],
    reviewers: reviewers.isNotEmpty || reviewer == null
        ? reviewers
        : [HubReviewer(reviewer)],
    createdBy: _int(row['createdByUserId']),
    dueOn: _day(row['dueOn']),
    internalOn: _day(row['internalOn']),
    reviewOn: _day(row['reviewOn']),
    important: row['important'] == true,
    approval: row['approval'] == true,
    archived: row['archived'] == true,
    commentCount: _count(row['commentCount']),
    fileCount: _count(row['fileCount']),
    checkTotal: _count(row['checkTotal']),
    checkDone: _count(row['checkDone']),
  );
}

List<HubTask> parseHubTasks(Object? raw) => [
  for (final row in hubRows(hubMap(raw)['items'])) ?parseHubTask(row),
];

HubEvent? _event(Object? raw) {
  final row = hubMap(raw);
  final id = _text(row['id']);
  if (id.isEmpty) return null;
  return HubEvent(
    id: id,
    kind: _text(row['kind']),
    actor: _text(row['actor']),
    text: _text(row['text']),
    at: _time(row['at'] ?? row['createdAt']),
    task: _text(row['taskTitle']),
    taskId: _text(row['taskId']),
    project: _text(row['projectLabel']),
  );
}

HubFile? _file(Object? raw) {
  final row = hubMap(raw);
  final id = _text(row['id']);
  final name = _text(row['name']);
  if (id.isEmpty || name.isEmpty) return null;
  return HubFile(
    id: id,
    name: name,
    size: _text(row['size']).replaceFirst('KB', 'КБ').replaceFirst('MB', 'МБ'),
    createdAt: _time(row['createdAt']),
    checkId: _text(row['checkId']),
    commentId: _text(row['commentId']),
  );
}

HubComment? _comment(Object? raw) {
  final row = hubMap(raw);
  final id = _text(row['id']);
  final text = _text(row['text']);
  if (id.isEmpty || text.isEmpty) return null;
  return HubComment(
    id: id,
    text: text,
    author: _text(row['author']),
    authorId: _int(row['authorUserId']),
    createdAt: _time(row['createdAt']),
  );
}

HubCheck? _check(Object? raw) {
  final row = hubMap(raw);
  final id = _text(row['id']);
  final label = _text(row['label']);
  if (id.isEmpty || label.isEmpty) return null;
  return HubCheck(
    id: id,
    label: label,
    done: row['done'] == true,
    notes: [
      for (final note in hubRows(row['notes']).map(hubMap))
        if (_text(note['text']).isNotEmpty)
          HubNote(_text(note['id']), _text(note['text'])),
    ],
  );
}

HubAction? parseHubAction(Object? raw) => raw == 'return'
    ? HubAction.returned
    : HubAction.values
          .where((action) => action != HubAction.returned)
          .where((action) => action.name == raw)
          .firstOrNull;

String hubActionKey(HubAction action) =>
    action == HubAction.returned ? 'return' : action.name;

String? _uploadNote(Object? raw) {
  final row = hubMap(raw);
  final name = _text(row['name']);
  final kept = _text(row['keptWhole']);
  final skipped = [
    for (final line in hubRows(row['skipped']))
      if (_text(line).isNotEmpty) _text(line),
  ];
  if (name.isEmpty) return null;
  return [
    if (kept.isNotEmpty)
      'Архив «$name» добавлен целиком: $kept'
    else
      'Из архива «$name» добавлено файлов: ${_count(row['unpacked'])}',
    if (skipped.isNotEmpty) 'Не добавлены: ${skipped.join(', ')}',
  ].join('. ');
}

HubDetail? parseHubDetail(Object? raw) {
  final row = hubMap(raw);
  final task = parseHubTask(row);
  if (task == null) return null;
  final actions = row['actions'];
  return HubDetail(
    task: task,
    comments: [for (final item in hubRows(row['comments'])) ?_comment(item)],
    files: [for (final item in hubRows(row['files'])) ?_file(item)],
    checks: [for (final item in hubRows(row['checks'])) ?_check(item)],
    history: [for (final item in hubRows(row['history'])) ?_event(item)],
    actions: actions is List
        ? {for (final item in actions) ?parseHubAction(item)}
        : null,
    createdId: _text(row['createdId']),
    uploadNotes: [
      for (final item in hubRows(row['archives'])) ?_uploadNote(item),
    ],
  );
}

List<HubColumn> parseHubColumns(Object? raw, List<HubColumn> builtin) {
  final row = hubMap(hubMap(raw)['columns']);
  final all = <String, HubColumn>{
    for (final column in builtin) column.id: column,
    for (final item in hubRows(row['custom']).map(hubMap))
      if (_text(item['id']).isNotEmpty && _text(item['title']).isNotEmpty)
        _text(item['id']): (id: _text(item['id']), label: _text(item['title'])),
  };
  final order = {
    for (final id in hubRows(row['order']))
      if (all.containsKey(id)) id as String,
    ...all.keys,
  };
  return [for (final id in order) all[id]!];
}

List<HubTeam> parseHubTeams(Object? raw) => [
  for (final row in hubRows(hubMap(raw)['teams']).map(hubMap))
    if (_text(row['id']).isNotEmpty)
      HubTeam(
        id: _text(row['id']),
        name: _text(row['name']),
        partnerId: _int(row['partnerId']),
        members: [for (final item in hubRows(row['members'])) ?_person(item)],
        grants: [for (final item in hubRows(row['temps'])) ?_grant(item)],
        canManage: row['canManage'] == true,
      ),
];

HubGrant? _grant(Object? raw) {
  final row = hubMap(raw);
  final person = _person(row, idKey: 'userId');
  final id = _text(row['id']);
  if (person == null || id.isEmpty || row['active'] == false) return null;
  return HubGrant(
    id: id,
    person: person,
    expiresOn: _day(row['expiresOn']),
    grantedBy: _text(row['grantedBy']),
  );
}

HubProject? _project(Object? raw) {
  final row = hubMap(raw);
  final id = _text(row['id']);
  if (id.isEmpty) return null;
  final stages = hubMap(row['stages']);
  return HubProject(
    id: id,
    name: _text(row['name']),
    stage:
        HubStage.values.asNameMap()[_text(row['stage'])] ?? HubStage.progress,
    total: _count(row['total']),
    done: _count(row['done']),
    overdue: _count(row['overdue']),
    stages: {
      for (final stage in HubStage.values) stage: _count(stages[stage.name]),
    },
    nextDue: _day(row['nextDue']),
  );
}

HubStats parseHubStats(Object? raw) {
  final row = hubMap(raw);
  final totals = hubMap(row['totals']);
  return HubStats(
    totals: HubTotals(
      open: _count(totals['open']),
      overdue: _count(totals['overdue']),
      dueWeek: _count(totals['dueWeek']),
      review: _count(totals['review']),
      changes: _count(totals['changes']),
      done30: _count(totals['done30']),
      returned30: _count(totals['returned30']),
    ),
    people: {
      for (final item in hubRows(row['people']).map(hubMap))
        if (_int(item['userId']) case final id?)
          id: HubLoad(
            open: _count(item['open']),
            overdue: _count(item['overdue']),
            review: _count(item['review']),
            done30: _count(item['done30']),
          ),
    },
    projects: [for (final item in hubRows(row['projects'])) ?_project(item)],
  );
}

List<HubMatter> parseHubMatters(Object? raw) => [
  for (final row in hubRows(raw is Map ? raw['items'] : raw).map(hubMap))
    if (_text(row['id']).isNotEmpty &&
        row['isArchived'] != true &&
        row['isPaused'] != true)
      HubMatter(
        id: _text(row['id']),
        name: _text(row['name']).isEmpty ? '—' : _text(row['name']),
        client: _text(row['clientName']),
      ),
]..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));

HubTimeEntry _entry(Object? raw) {
  final row = hubMap(raw);
  final hours = row['hours'];
  return HubTimeEntry(
    id: '${row['id'] ?? ''}',
    hours: hours is num ? hours.toDouble() : double.tryParse('$hours') ?? 0,
    project: [
      _text(row['clientName']),
      _text(row['projectName']),
    ].where((text) => text.isNotEmpty).join(' · '),
    task: _text(row['taskName']),
    note: _text(row['description']),
  );
}

List<HubDayPerson> parseHubDay(Object? hub, Object? time) {
  final names = <int, String>{};
  final events = <int, List<HubEvent>>{};
  final entries = <int, List<HubTimeEntry>>{};
  for (final row in hubRows(hubMap(hub)['people']).map(hubMap)) {
    final id = _int(row['userId']);
    if (id == null || id <= 0) continue;
    names[id] = _text(row['name']);
    events[id] = [for (final item in hubRows(row['events'])) ?_event(item)];
  }
  for (final row in hubRows(hubMap(time)['people']).map(hubMap)) {
    final id = _int(row['authUserId']);
    if (id == null || id <= 0) continue;
    entries[id] = [for (final item in hubRows(row['entries'])) _entry(item)];
  }
  return [
    for (final id in {...events.keys, ...entries.keys})
      HubDayPerson(
        id: id,
        name: names[id] ?? '',
        events: events[id] ?? const [],
        entries: entries[id] ?? const [],
      ),
  ];
}

HubLayout parseHubLayout(Object? raw) {
  final row = hubMap(raw);
  final owned = <String>{};
  final seen = <String>{};
  List<String> ids(Object? raw) => [
    for (final id in hubRows(raw))
      if (_text(id).isNotEmpty) _text(id),
  ];
  return HubLayout(
    folders: [
      for (final item in hubRows(row['folders']).map(hubMap))
        if (_text(item['id']).isNotEmpty && seen.add(_text(item['id'])))
          HubFolder(
            id: _text(item['id']),
            name: _text(item['name']),
            color:
                HubFolderColor.values.asNameMap()[_text(item['color'])] ??
                HubFolderColor.slate,
            projectIds: [
              for (final id in ids(item['projectIds']))
                if (owned.add(id)) id,
            ],
            collapsed: item['collapsed'] == true,
          ),
    ],
    archived: ids(row['archivedProjects']).toSet(),
  );
}

HubArchive parseHubArchive(Object? raw) {
  final data = hubMap(raw);
  if (data['supported'] != true) {
    final reason = _text(data['reason']);
    return HubArchive(
      problem: reason.isEmpty
          ? 'Не удалось открыть архив. Скачайте его.'
          : reason,
    );
  }
  final entries = <HubArchiveEntry>[];
  for (final row in hubRows(data['entries']).map(hubMap)) {
    final path = _text(row['path']);
    final index = _int(row['index']);
    if (index == null ||
        path.isEmpty ||
        row['dir'] == true ||
        path.startsWith('__MACOSX/')) {
      continue;
    }
    final cut = path.lastIndexOf('/');
    entries.add((
      index: index,
      name: path.substring(cut + 1),
      folder: cut > 0 ? path.substring(0, cut) : '',
      size: _count(row['size']),
      locked: row['encrypted'] == true,
    ));
  }
  String key(HubArchiveEntry entry) =>
      '${entry.folder}/${entry.name}'.toLowerCase();
  return HubArchive(entries: entries..sort((a, b) => key(a).compareTo(key(b))));
}
