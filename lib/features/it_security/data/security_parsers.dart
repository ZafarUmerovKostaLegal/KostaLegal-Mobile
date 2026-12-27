import '../domain/security_logic.dart';
import '../domain/security_models.dart';

final _control = RegExp(r'[\x00-\x1F\x7F]');
final _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
  r'[0-9a-fA-F]{12}$',
);
final _slashes = RegExp(r'[\\/]');

bool isStoredId(String id) => _uuid.hasMatch(id);

String _text(Object? value) =>
    value == null ? '' : '$value'.replaceAll(_control, '').trim();

int? _int(Object? value) => switch (value) {
  final num n when n.isFinite => n.toInt(),
  final String s => int.tryParse(s.trim()),
  _ => null,
};

int _size(Object? value) {
  final size = _int(value) ?? 0;
  return size < 0 ? 0 : size;
}

DateTime? _time(Object? value) => DateTime.tryParse(_text(value))?.toLocal();

Iterable<Map> _rows(Object? raw) {
  final list = raw is Map ? raw['items'] : raw;
  return list is List ? list.whereType<Map>() : const [];
}

GuardUser _user(Map row) {
  final account = _text(row['windowsUser']);
  return GuardUser(
    host: _text(row['host']),
    account: account.isEmpty ? 'unknown' : account,
  );
}

GuardChannel _channel(String code, String process, GuardKind kind) {
  for (final channel in GuardChannel.values) {
    if (channel.code == code) return channel;
  }
  if (kind == GuardKind.clip) return GuardChannel.clip;
  final name = process.toLowerCase();
  if (name.contains('telegram')) return GuardChannel.telegram;
  return const ['chrome', 'msedge', 'firefox', 'opera'].any(name.contains)
      ? GuardChannel.browser
      : GuardChannel.fs;
}

String _folder(String path) {
  final slash = path.lastIndexOf(_slashes);
  return slash <= 0 ? '' : path.substring(0, slash);
}

List<GuardEvent> parseGuardEvents(Object? raw) => newestFirst([
  for (final row in _rows(raw))
    if (_text(row['id']) case final id when id.isNotEmpty) _event(id, row),
]);

GuardEvent _event(String id, Map row) {
  final kindCode = _text(row['kind']);
  final statusCode = _text(row['status']);
  final kind = GuardKind.values.firstWhere(
    (kind) => kind.code == kindCode,
    orElse: () => GuardKind.send,
  );
  final process = _text(row['process']);
  final name = _text(row['fileName']);
  return GuardEvent(
    id: id,
    user: _user(row),
    kind: kind,
    status: GuardStatus.values.firstWhere(
      (status) => status.code == statusCode,
      orElse: () => GuardStatus.blocked,
    ),
    channel: _channel(_text(row['channel']), process, kind),
    name: name.isEmpty ? 'файл' : name,
    at: _time(row['occurredAt']),
    folder: _folder(_text(row['filePath'])),
    process: process,
    target: _text(row['resource']),
    note: _text(row['note']),
    size: _size(row['fileSize']),
    hasFile: row['hasFile'] == true,
  );
}

List<GuardLimit> parseGuardLimits(Object? raw) => [
  for (final row in _rows(raw))
    GuardLimit(
      host: _text(row['host']),
      account: _text(row['windowsUser']),
      megabytes: _int(row['dailyLimitMb']),
    ),
];

GuardStorage parseGuardStorage(Object? raw) {
  final files = [
    for (final row in _rows(raw))
      if (_text(row['id']) case final id when isStoredId(id))
        StoredFile(
          id: id,
          name: switch (_text(row['fileName'])) {
            '' => 'file',
            final name => name,
          },
          user: _user(row),
          size: _size(row['fileSize']),
          at: _time(row['occurredAt']),
          copies: switch (_int(row['copies'])) {
            final int copies when copies > 0 => copies,
            _ => 1,
          },
          users: switch (row['users']) {
            final List people => [
              for (final person in people.whereType<Map>()) _user(person),
            ],
            _ => const [],
          },
        ),
  ];
  final total = raw is Map ? _int(raw['totalBytes']) : null;
  return GuardStorage(
    total: total == null || total < 0 ? storedBytes(files) : total,
    files: files,
  );
}
