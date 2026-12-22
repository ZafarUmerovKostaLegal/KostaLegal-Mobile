import 'dart:convert';

import '../../time_tracking/domain/entities/outlook_calendar_event.dart';
import '../domain/todo_models.dart';

const todoCardBodyMarker = '<<<KL_TODO_CARD_JSON>>>';
const _mediaPrefix = '/api/v1/media/';

int? _int(Object? v) => switch (v) {
  final num n when n.isFinite => n.toInt(),
  final String s => int.tryParse(s.trim()),
  _ => null,
};

String _text(Object? v) => v is String ? v : '';

String? _nonEmpty(Object? v) {
  final text = _text(v).trim();
  return text.isEmpty ? null : text;
}

DateTime? _date(Object? v) {
  final text = _nonEmpty(v);
  return text == null ? null : DateTime.tryParse(text)?.toLocal();
}

List<Map<String, dynamic>> _maps(Object? raw) => [
  if (raw is List)
    for (final item in raw)
      if (item is Map) Map<String, dynamic>.from(item),
];

List<Map<String, dynamic>> _ordered(Object? raw) {
  final indexed = _maps(raw).indexed.toList()
    ..sort((a, b) {
      final order = (_int(a.$2['position']) ?? 0).compareTo(
        _int(b.$2['position']) ?? 0,
      );
      return order != 0 ? order : a.$1 - b.$1;
    });
  return [for (final (_, item) in indexed) item];
}

({String description, Map<String, dynamic> extras}) splitTodoCardBody(
  String? raw,
) {
  final text = raw?.trim() ?? '';
  final plain = (description: text, extras: const <String, dynamic>{});
  final index = text.lastIndexOf(todoCardBodyMarker);
  if (index < 0) return plain;
  try {
    final decoded = jsonDecode(
      text.substring(index + todoCardBodyMarker.length),
    );
    if (decoded is List) {
      return (
        description: text.substring(0, index).trimRight(),
        extras: const {},
      );
    }
    if (decoded is! Map) return plain;
    return (
      description: text.substring(0, index).trimRight(),
      extras: Map<String, dynamic>.from(decoded),
    );
  } on FormatException {
    return plain;
  }
}

DateTime? _legacyDue(Map<String, dynamic> extras) {
  final day = DateTime.tryParse(_text(extras['dueDate']).trim());
  if (day == null) return null;
  final time = RegExp(
    r'^(\d{1,2}):(\d{1,2})',
  ).firstMatch(_text(extras['dueTime']).trim());
  return DateTime(
    day.year,
    day.month,
    day.day,
    (int.tryParse(time?.group(1) ?? '') ?? 23).clamp(0, 23),
    (int.tryParse(time?.group(2) ?? '') ?? 59).clamp(0, 59),
  );
}

String? todoMediaPath(String? raw) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;
  var path = value;
  if (RegExp('^https?://', caseSensitive: false).hasMatch(value)) {
    final uri = Uri.tryParse(value);
    if (uri == null) return null;
    path = uri.path;
  }
  path = '/${path.replaceFirst(RegExp('^/+'), '')}';
  const doubled = '${_mediaPrefix}api/v1/media/';
  while (path.contains(doubled)) {
    path = path.replaceFirst(doubled, _mediaPrefix);
  }
  final index = path.indexOf(_mediaPrefix);
  if (index >= 0) return path.substring(index);
  final stripped = path.substring(1);
  if (stripped.startsWith('todo_board_backgrounds/') ||
      stripped.startsWith('desktop_backgrounds/')) {
    return '$_mediaPrefix$stripped';
  }
  return null;
}

TodoBoard parseTodoBoard(Map<String, dynamic> json) => TodoBoard(
  id: _int(json['id']) ?? 0,
  title: _text(json['title']),
  visibility: _nonEmpty(json['visibility']) ?? 'personal',
  color: _nonEmpty(json['color']),
  role: _nonEmpty(json['my_role'] ?? json['myRole']),
  backgroundPath: todoMediaPath(
    _nonEmpty(json['background_url'] ?? json['backgroundUrl']),
  ),
  labels: [
    for (final l in _ordered(json['board_labels'] ?? json['boardLabels']))
      _label(l),
  ],
  columns: [
    for (final c in _ordered(json['columns']))
      TodoColumn(
        id: _int(c['id']) ?? 0,
        title: _text(c['title']),
        color: _text(c['color']),
        collapsed: (c['is_collapsed'] ?? c['isCollapsed']) == true,
        archived: (c['is_archived'] ?? c['isArchived']) == true,
        cards: [for (final card in _ordered(c['cards'])) parseTodoCard(card)],
      ),
  ],
);

TodoLabel _label(Map<String, dynamic> json) => TodoLabel(
  id: _int(json['id']) ?? 0,
  title: _text(json['title']),
  color: _nonEmpty(json['color']) ?? '#6b7280',
  position: _int(json['position']) ?? 0,
);

TodoCard parseTodoCard(Map<String, dynamic> json) {
  final (:description, :extras) = splitTodoCardBody(_nonEmpty(json['body']));
  final labels = [for (final l in _maps(json['labels'])) _label(l)];
  final checklist = [
    for (final i in _ordered(json['checklist']))
      TodoCheckItem(
        id: _int(i['id']) ?? 0,
        title: _text(i['title']),
        done: i['is_done'] == true,
        position: _int(i['position']) ?? 0,
      ),
  ];
  final participants = _ids(json['participant_user_ids']);
  final attachments = [
    for (final a in _maps(json['attachments'])) _attachment(a),
  ];
  return TodoCard(
    id: '${_int(json['id']) ?? 0}',
    title: _text(json['title']),
    description: description,
    createdAt: _date(json['created_at']),
    dueAt: _date(json['due_at']) ?? _legacyDue(extras),
    completed: json['is_completed'] == true,
    archived: json['is_archived'] == true,
    labels: labels.isNotEmpty
        ? labels
        : [
            for (final (i, l) in _maps(extras['labels']).indexed)
              TodoLabel(
                id: -i - 1,
                title: _text(l['text'] ?? l['name']),
                color: _nonEmpty(l['color']) ?? '#6b7280',
              ),
          ],
    checklist: checklist.isNotEmpty
        ? checklist
        : [
            for (final (i, item) in _maps(extras['checklist']).indexed)
              TodoCheckItem(
                id: -i - 1,
                title: _text(item['text']),
                done: item['done'] == true,
                position: i,
              ),
          ],
    participantIds: participants.isNotEmpty
        ? participants
        : _ids(extras['members']),
    attachments: attachments.isNotEmpty
        ? attachments
        : [for (final a in _maps(extras['attachments'])) _attachment(a)],
    comments: [
      for (final c in _maps(json['comments']))
        TodoComment(
          id: _int(c['id']) ?? 0,
          userId: _int(c['user_id']) ?? 0,
          body: _text(c['body']),
          createdAt: _date(c['created_at']),
        ),
    ],
  );
}

List<int> _ids(Object? raw) => [
  if (raw is List)
    for (final v in raw) ?_int(v),
];

TodoAttachment _attachment(Map<String, dynamic> json) => TodoAttachment(
  id: _int(json['id']) ?? 0,
  name:
      _nonEmpty(
        json['original_filename'] ?? json['originalFilename'] ?? json['name'],
      ) ??
      'Вложение',
  mimeType: _nonEmpty(json['mime_type'] ?? json['mimeType']),
  sizeBytes: _int(json['size_bytes'] ?? json['sizeBytes']),
  mediaUrl: todoMediaPath(_nonEmpty(json['media_url'] ?? json['mediaUrl'])),
);

TodoBoardsList parseTodoBoards(Map<String, dynamic> json) => TodoBoardsList(
  items: [
    for (final b in _maps(json['items']))
      TodoBoardSummary(
        id: _int(b['id']) ?? 0,
        title: _text(b['title']),
        visibility: _nonEmpty(b['visibility']) ?? 'personal',
        color: _nonEmpty(b['color']),
        backgroundPath: todoMediaPath(_nonEmpty(b['background_url'])),
        role: _nonEmpty(b['my_role']),
      ),
  ],
  currentId: _int(json['current_board_id']),
  lastSelectedId: _int(json['last_selected_board_id']),
);

List<TodoInvite> parseTodoInvites(Object? json) => [
  for (final i in _maps(json is Map ? json['items'] : json))
    TodoInvite(
      id: _int(i['id']) ?? 0,
      boardId: _int(i['board_id']) ?? 0,
      boardTitle: _text(i['board_title']),
      role: _text(i['role_offered']),
      status: _text(i['status']),
    ),
];

List<TodoMember> parseTodoMembers(Object? json) => [
  for (final m in _maps(json is Map ? json['items'] : json))
    TodoMember(
      userId: _int(m['user_id']) ?? 0,
      role: _text(m['role']).trim().toLowerCase(),
    ),
];

List<TodoPerson> parseTodoPeople(Object? json) => [
  for (final p in _maps(json is Map ? json['items'] : json))
    if ((_int(p['id']) ?? 0) > 0)
      TodoPerson(
        id: _int(p['id'])!,
        name: _text(p['display_name']),
        email: _text(p['email']),
        position: _text(p['position']),
        unavailable: p['is_blocked'] == true || p['is_archived'] == true,
      ),
];

List<TodoCalendarEvent> parseTodoEvents(Object? json) {
  final events = <TodoCalendarEvent>[];
  for (final e in _maps(json is Map ? json['value'] : json)) {
    final start = _eventDate(e['start']);
    final id = _nonEmpty(e['id']);
    if (start == null || id == null) continue;
    final body = e['body'];
    events.add(
      TodoCalendarEvent(
        id: id,
        start: start,
        end: _eventDate(e['end']),
        subject: _text(e['subject']),
        body: todoPlainText(
          _nonEmpty(body is Map ? body['content'] : body) ??
              _text(e['bodyPreview']),
        ),
      ),
    );
  }
  return events..sort((a, b) => a.start.compareTo(b.start));
}

DateTime? _eventDate(Object? raw) => raw is Map
    ? OutlookCalendarHelpers.parseDateTime(
        _nonEmpty(raw['dateTime']),
        _nonEmpty(raw['timeZone']),
      )
    : null;

String todoPlainText(String html) => html
    .replaceAll(
      RegExp(
        r'<(style|script|head)[^>]*>.*?</\1>',
        caseSensitive: false,
        dotAll: true,
      ),
      '',
    )
    .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
    .replaceAll(
      RegExp(r'<br\s*/?>|</(p|div|li|tr|h\d)>', caseSensitive: false),
      '\n',
    )
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&')
    .replaceAll('\r', '')
    .replaceAll(RegExp(r'[ \t]+\n'), '\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

String todoExportName(String? disposition, int boardId) {
  final fallback = 'board-$boardId.json';
  if (disposition == null) return fallback;
  final encoded = RegExp(
    r"filename\*=(?:UTF-8'')?([^;]+)",
    caseSensitive: false,
  ).firstMatch(disposition);
  String? name;
  if (encoded != null) {
    try {
      name = Uri.decodeComponent(encoded.group(1)!.trim());
    } on ArgumentError {
      name = null;
    }
  }
  name ??= RegExp(
    r'filename="?([^";]+)"?',
    caseSensitive: false,
  ).firstMatch(disposition)?.group(1);
  final clean = name?.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim() ?? '';
  return clean.isEmpty ? fallback : clean;
}
