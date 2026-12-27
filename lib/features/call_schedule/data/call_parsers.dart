import '../domain/call_models.dart';

String _text(Object? raw) => raw is String ? raw.trim() : '';

Map<Object?, Object?> _map(Object? raw) => raw is Map ? raw : const {};

List<Object?> _list(Object? raw) => raw is List ? raw : const [];

CallMailbox parseMailbox(Object? raw) {
  final body = _map(raw);
  return CallMailbox(
    address: _text(body['mailbox']),
    calendars: [
      for (final row in _list(body['calendars']).map(_map))
        if ('${row['id'] ?? ''}'.isNotEmpty)
          CallCalendar(
            id: '${row['id']}',
            name: _text(row['name']).isEmpty
                ? '${row['id']}'
                : _text(row['name']),
          ),
    ],
  );
}

List<CallEvent> parseCallEvents(Object? raw) => [
  for (final row in _list(_map(raw)['events'])) ?parseCallEvent(row),
];

DateTime? _graphTime(Map<Object?, Object?> block) {
  final parsed = DateTime.tryParse(_text(block['dateTime']));
  if (parsed == null || parsed.isUtc) return parsed;
  if (_text(block['timeZone']).toUpperCase() != 'UTC') return parsed;
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
  );
}

CallEvent? parseCallEvent(Object? raw) {
  final row = _map(raw);
  final id = _text(row['id']);
  final start = _graphTime(_map(row['start']));
  if (id.isEmpty || start == null) return null;
  final end = _graphTime(_map(row['end']));
  final minutes = end == null ? 0 : end.difference(start).inMinutes;
  final allDay =
      row['isAllDay'] == true ||
      (start.isUtc &&
          start.hour == 0 &&
          start.minute == 0 &&
          minutes > 0 &&
          minutes % (24 * 60) == 0);
  final html = _text(_map(row['body'])['content']);
  final description = _plain(html);
  final subject = _text(row['subject']);
  return CallEvent(
    id: id,
    title: subject.isEmpty ? 'Без темы' : subject,
    start: allDay
        ? DateTime(start.year, start.month, start.day)
        : start.toLocal(),
    minutes: minutes < 0 ? 0 : minutes,
    allDay: allDay,
    place: _text(_map(row['location'])['displayName']),
    participants: [
      for (final person in _list(row['attendees']).map(_map))
        ?_person(_map(person['emailAddress'])),
    ],
    description: description,
    links: _links(row, '$description ${_hrefs(html)} $subject'),
  );
}

String? _person(Map<Object?, Object?> email) {
  final name = _text(email['name']);
  final address = _text(email['address']);
  if (name.isEmpty) return address.isEmpty ? null : address;
  return address.isEmpty || address == name ? name : '$name ($address)';
}

final _providers = [
  (
    'teams',
    RegExp(
      r'''https?://(?:[\w-]+\.)?teams\.(?:microsoft|live)\.com(?:/[^\s<"']*)?''',
      caseSensitive: false,
    ),
  ),
  (
    'zoom',
    RegExp(
      r'''https?://(?:[\w-]+\.)?zoom\.us/[^\s<"']+''',
      caseSensitive: false,
    ),
  ),
  (
    'meet',
    RegExp(r'''https?://meet\.google\.com/[^\s<"']+''', caseSensitive: false),
  ),
  (
    'webex',
    RegExp(
      r'''https?://(?:[\w-]+\.)?webex\.com/[^\s<"']+''',
      caseSensitive: false,
    ),
  ),
];

List<CallLink> _links(Map<Object?, Object?> row, String text) {
  final links = <String, CallLink>{};
  void add(String url, String kind) {
    if (url.isNotEmpty) links.putIfAbsent(url, () => CallLink(url, kind));
  }

  final enriched = [
    for (final item in _list(row['meetingLinks']).map(_map))
      if (_text(item['url']).isNotEmpty)
        CallLink(
          _text(item['url']),
          _text(item['kind']).isEmpty ? 'other' : _text(item['kind']),
        ),
  ];
  if (enriched.isNotEmpty) {
    final primary = _text(row['meetingJoinUrl']);
    final match = enriched.where((link) => link.url == primary).firstOrNull;
    add(primary, match?.kind ?? 'other');
    for (final link in enriched) {
      add(link.url, link.kind);
    }
    return links.values.toList();
  }
  final source = '${_text(_map(row['onlineMeeting'])['joinUrl'])} $text';
  for (final (kind, pattern) in _providers) {
    add(pattern.firstMatch(source)?.group(0) ?? '', kind);
  }
  add(_text(row['webLink']), 'other');
  return links.values.toList();
}

String _hrefs(String html) => [
  for (final match in RegExp(
    r'''href\s*=\s*["']([^"']+)["']''',
    caseSensitive: false,
  ).allMatches(html))
    _entities(match.group(1)!),
].join(' ');

String _plain(String html) {
  final marked = html
      .replaceAll(
        RegExp(
          r'<(style|script|head)\b.*?</\1>',
          caseSensitive: false,
          dotAll: true,
        ),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(
        RegExp(r'<br\s*/?>|</(p|div|li|tr|h\d)>', caseSensitive: false),
        '\n',
      )
      .replaceAll(RegExp(r'<[^>]+>'), ' ');
  return _entities(marked)
      .split('\n')
      .map((line) => line.replaceAll(RegExp(r'\s+'), ' ').trim())
      .where((line) => line.isNotEmpty)
      .join('\n');
}

String _entities(String text) => text
    .replaceAll(RegExp('&nbsp;', caseSensitive: false), ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAllMapped(
      RegExp(r'&#(?:x([0-9a-f]+)|(\d+));', caseSensitive: false),
      (match) {
        final hex = match.group(1);
        final code = hex == null
            ? int.tryParse(match.group(2)!)
            : int.tryParse(hex, radix: 16);
        return code == null || code > 0x10FFFF
            ? match.group(0)!
            : String.fromCharCode(code);
      },
    )
    .replaceAll('&amp;', '&');

CallDayFile? parseDayFile(Object? raw) {
  final row = _map(raw);
  final id = '${row['id'] ?? ''}'.trim();
  if (id.isEmpty) return null;
  final name = _text(row['originalName'] ?? row['original_name']);
  int number(Object? value) => int.tryParse('${value ?? ''}') ?? 0;
  return CallDayFile(
    id: id,
    name: name.isEmpty ? 'file' : name,
    size: number(row['sizeBytes'] ?? row['size_bytes']),
    uploadedBy: number(row['uploadedByUserId'] ?? row['uploaded_by_user_id']),
  );
}

List<CallDayFile> parseDayFiles(Object? raw) => [
  for (final row in _list(raw)) ?parseDayFile(row),
];

Map<String, int> parseFileCounts(Object? raw) => {
  for (final MapEntry(:key, :value) in _map(_map(raw)['counts']).entries)
    if (value is num && value > 0) '$key': value.toInt(),
};
