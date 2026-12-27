import '../domain/hr_models.dart';

String _text(Object? value) => value == null ? '' : '$value'.trim();

int? _int(Object? value) => switch (value) {
  final num n => n.toInt(),
  final String s => int.tryParse(s.trim()),
  _ => null,
};

String _day(Object? value) => _text(value).split('T').first;

Iterable<Map> _rows(Object? raw) {
  final list = raw is Map ? raw['items'] : raw;
  return list is List ? list.whereType<Map>() : const [];
}

Map<int, String> parsePhotoVersions(Object? raw) => {
  for (final row in _rows(raw))
    if (_int(row['userId'] ?? row['user_id']) case final id?)
      id: _text(row['updatedAt'] ?? row['updated_at']),
};

PersonnelFile? parsePersonnelFile(Object? raw) {
  if (raw is! Map) return null;
  final id = _text(raw['id']);
  final userId = _int(raw['userId'] ?? raw['user_id']);
  if (id.isEmpty || userId == null) return null;
  final name = _text(raw['filename']);
  return PersonnelFile(
    id: id,
    userId: userId,
    slot: _text(raw['slot']),
    name: name.isEmpty ? 'Документ' : name,
    type: _text(raw['contentType'] ?? raw['content_type']).toLowerCase(),
    size: _int(raw['byteSize'] ?? raw['byte_size']) ?? 0,
    primary: (raw['isPrimary'] ?? raw['is_primary']) == true,
    created: _text(raw['createdAt'] ?? raw['created_at']),
  );
}

List<PersonnelFile> parsePersonnelFiles(Object? raw) => [
  for (final row in _rows(raw)) ?parsePersonnelFile(row),
];

List<ScheduleEmployee> parseScheduleEmployees(Object? raw) => [
  for (final row in _rows(raw))
    if (_int(row['id']) case final id?)
      ScheduleEmployee(
        id: id,
        userId: _int(row['auth_user_id'] ?? row['authUserId']),
        note: _text(row['planned_period_note'] ?? row['plannedPeriodNote']),
      ),
];

List<BasisDocument> parseBasisDocuments(Object? raw) => [
  for (final entry in _rows(raw))
    if (_int(entry['id']) case final entryId?)
      for (final row in _rows(entry['documents']))
        if (_int(row['id']) case final id?)
          BasisDocument(
            entryId: entryId,
            id: id,
            name: switch (_text(
              row['original_filename'] ?? row['originalFilename'],
            )) {
              '' => 'Документ $id',
              final name => name,
            },
            size: _int(row['size_bytes'] ?? row['sizeBytes']) ?? 0,
            label: _text(entry['label_ru'] ?? entry['labelRu']),
            from: _day(entry['date_from'] ?? entry['dateFrom']),
            to: _day(entry['date_to'] ?? entry['dateTo']),
          ),
];
