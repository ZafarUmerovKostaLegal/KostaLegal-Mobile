import '../../domain/entities/tt_duplicates.dart';

typedef _Row = Map<String, Object?>;

Iterable<_Row> _rows(Object? raw, String key) sync* {
  final list = raw is Map ? raw[key] : raw;
  if (list is! List) return;
  for (final row in list) {
    if (row is Map) yield Map<String, Object?>.from(row);
  }
}

String _text(_Row row, String snake, [String? camel]) =>
    '${row[snake] ?? row[camel] ?? ''}'.trim();

double _number(_Row row, String snake, [String? camel]) =>
    double.tryParse(_text(row, snake, camel)) ?? 0;

String _day(_Row row) {
  final text = _text(row, 'work_date', 'workDate');
  return text.length > 10 ? text.substring(0, 10) : text;
}

double _hours(_Row row) => _text(row, 'rounded_hours', 'roundedHours').isEmpty
    ? _number(row, 'hours')
    : _number(row, 'rounded_hours', 'roundedHours');

DuplicateEntry? _entry(_Row row) {
  final id = _text(row, 'entry_id', 'entryId');
  final user = _number(row, 'auth_user_id', 'authUserId').toInt();
  if (id.isEmpty || user <= 0) return null;
  return DuplicateEntry(
    id: id,
    userId: user,
    workDate: _day(row),
    userName: _text(row, 'user_name', 'userName'),
    taskName: _text(row, 'task_name', 'taskName'),
    note: _text(row, 'description'),
    hours: _hours(row),
    amount: _number(row, 'billable_amount', 'billableAmount'),
    currency: _text(row, 'currency'),
    createdAt: _text(row, 'created_at', 'createdAt'),
  );
}

List<DuplicateGroup> parseDuplicateGroups(Object? raw) => [
  for (final row in _rows(raw, 'groups'))
    DuplicateGroup(
      id: _text(row, 'group_id', 'groupId'),
      workDate: _day(row),
      userId: _number(row, 'auth_user_id', 'authUserId').toInt(),
      userName: _text(row, 'user_name', 'userName'),
      taskName: _text(row, 'task_name', 'taskName'),
      entries: [for (final entry in _rows(row, 'entries')) ?_entry(entry)],
    ),
];

ArchiveResult parseArchiveResult(Object? raw) {
  final row = raw is Map ? Map<String, Object?>.from(raw) : <String, Object?>{};
  return ArchiveResult(
    archived: _number(row, 'archived_count', 'archivedCount').toInt(),
    skipped: [for (final item in _rows(row, 'skipped')) _text(item, 'reason')],
  );
}

List<ArchivedEntry> parseArchivedEntries(Object? raw) => [
  for (final row in _rows(raw, 'items'))
    if (row['is_restored'] != true && row['isRestored'] != true)
      if (_text(row, 'archive_id', 'archiveId') case final id
          when id.isNotEmpty)
        ArchivedEntry(
          id: id,
          workDate: _day(row),
          userName: _text(row, 'user_name', 'userName'),
          taskName: _text(row, 'task_name', 'taskName'),
          note: _text(row, 'description'),
          hours: _hours(row),
          archivedAt: _text(row, 'archived_at', 'archivedAt'),
        ),
];
