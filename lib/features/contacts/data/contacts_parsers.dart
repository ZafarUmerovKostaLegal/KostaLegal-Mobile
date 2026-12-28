import '../../../core/auth/hidden_accounts.dart';
import '../domain/contacts_models.dart';

Iterable<Map<Object?, Object?>> _maps(Object? json) =>
    json is List ? json.whereType<Map<Object?, Object?>>() : const [];

Object? _any(Map<Object?, Object?> m, String camel, String snake) =>
    m[camel] ?? m[snake];

String _text(Object? value) => value == null ? '' : '$value'.trim();

int? _id(Object? value) {
  final id = value is num ? value.toInt() : int.tryParse(_text(value));
  return id == null || id <= 0 ? null : id;
}

bool _flag(Map<Object?, Object?> m, String camel, String snake) =>
    _any(m, camel, snake) == true;

List<Colleague> parseColleagues(Object? json) => [
  for (final m in _maps(json is Map ? json['items'] : json))
    if (_id(m['id']) case final id?)
      if (!_flag(m, 'isBlocked', 'is_blocked') &&
          !_flag(m, 'isArchived', 'is_archived') &&
          !isHiddenSystemUser(
            email: _text(m['email']),
            name: _text(_any(m, 'displayName', 'display_name')),
          ))
        Colleague(
          id: id,
          name: _text(_any(m, 'displayName', 'display_name')),
          email: _text(m['email']),
          role: _text(m['role']),
          position: _text(m['position']),
          picture: _text(m['picture']).isEmpty ? null : _text(m['picture']),
        ),
];

ClientPerson? parseClientPerson(Object? json) {
  if (json is! Map) return null;
  final id = _text(json['id']);
  return id.isEmpty
      ? null
      : ClientPerson(
          id: id,
          name: _text(json['name']),
          phone: _text(json['phone']),
          email: _text(json['email']),
        );
}

List<ClientPerson> parseClientPeople(Object? json) => [
  for (final m in _maps(json is Map ? json['items'] : json))
    ?parseClientPerson(m),
];

ContactClient? _client(Map<Object?, Object?> m) {
  final id = _text(m['id']);
  if (id.isEmpty) return null;
  final name = _text(_any(m, 'contactName', 'contact_name'));
  return ContactClient(
    id: id,
    name: _text(m['name']),
    address: _text(m['address']),
    phone: _text(m['phone']),
    email: _text(m['email']),
    primary: name.isEmpty
        ? null
        : ClientPerson(
            id: 'primary',
            name: name,
            phone: _text(_any(m, 'contactPhone', 'contact_phone')),
            email: _text(_any(m, 'contactEmail', 'contact_email')),
          ),
    extra: parseClientPeople(_any(m, 'extraContacts', 'extra_contacts')),
    archived: _flag(m, 'isArchived', 'is_archived'),
  );
}

({List<ContactClient> items, int received, int? total}) parseClientsPage(
  Object? json,
) {
  final rows = _maps(json is Map ? json['items'] : json).toList();
  final total = json is Map ? json['total'] : null;
  return (
    items: [for (final m in rows) ?_client(m)],
    received: rows.length,
    total: total is num ? total.toInt() : null,
  );
}

InternalExtension? parseInternalExtension(Object? json) {
  if (json is! Map) return null;
  final id = _id(json['id']);
  return id == null
      ? null
      : InternalExtension(
          id: id,
          fullName: _text(_any(json, 'fullName', 'full_name')),
          extension: _text(json['extension']),
        );
}

List<InternalExtension> parseInternalExtensions(Object? json) => [
  for (final m in _maps(json)) ?parseInternalExtension(m),
];
