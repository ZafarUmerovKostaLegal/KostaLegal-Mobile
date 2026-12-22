import 'contacts_models.dart';

final _spaces = RegExp(r'\s+');
final _notDigit = RegExp(r'\D');
final _phoneQuery = RegExp(r'^[\d\s()+-]+$');
final _chunks = RegExp(r'\d+|\D+');

String _key(String text) =>
    text.trim().toLowerCase().replaceAll('ё', 'е').replaceAll(_spaces, ' ');

int _byName(String a, String b) => _key(a).compareTo(_key(b));

String contactInitials(String name) {
  final words = name.trim().split(_spaces).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  final first = words.first;
  return (words.length > 1
          ? '${first[0]}${words[1][0]}'
          : first.substring(0, first.length < 2 ? first.length : 2))
      .toUpperCase();
}

double contactHue(String name) {
  var hash = 0;
  for (final unit in name.codeUnits) {
    hash = (unit + ((hash << 5) - hash)).toSigned(32);
  }
  return (hash.abs() % 360).toDouble();
}

Uri? phoneUri(String raw) {
  final digits = raw.replaceAll(_notDigit, '');
  if (digits.isEmpty) return null;
  return Uri(
    scheme: 'tel',
    path: raw.trim().startsWith('+') ? '+$digits' : digits,
  );
}

Uri? mailUri(String raw) {
  final email = raw.trim();
  return email.isEmpty ? null : Uri(scheme: 'mailto', path: email);
}

List<ContactCard> colleagueCards(List<Colleague> colleagues) => [
  for (final c in colleagues)
    ContactCard(
      id: 'colleague-${c.id}',
      name: [
        c.name.trim(),
        c.email.trim(),
        'Сотрудник ${c.id}',
      ].firstWhere((v) => v.isNotEmpty),
      subtitle: [
        c.position.trim(),
        c.role.trim(),
      ].firstWhere((v) => v.isNotEmpty, orElse: () => ''),
      email: c.email.trim(),
      picture: c.picture,
    ),
]..sort((a, b) => _byName(a.name, b.name));

List<ContactCard> clientCards(List<ContactClient> clients) {
  final cards = <ContactCard>[];
  for (final client in clients) {
    if (client.archived) continue;
    final primary = client.primary;
    for (final person in [?primary, ...client.extra]) {
      if (person.name.trim().isEmpty) continue;
      cards.add(
        ContactCard(
          id: 'client-${client.id}-${person.id}',
          name: person.name.trim(),
          subtitle: client.name.trim(),
          phone: person.phone.trim(),
          email: person.email.trim(),
          isClient: true,
          isPrimary: identical(person, primary),
        ),
      );
    }
  }
  return cards..sort((a, b) => _byName(a.name, b.name));
}

bool _matches(String query, Iterable<String> fields) {
  final text = _key(fields.where((f) => f.isNotEmpty).join(' '));
  return _key(query).split(' ').every(text.contains);
}

List<ContactCard> searchContactCards(List<ContactCard> cards, String query) {
  if (query.trim().isEmpty) return cards;
  final digits = _phoneQuery.hasMatch(query)
      ? query.replaceAll(_notDigit, '')
      : '';
  return [
    for (final c in cards)
      if (_matches(query, [c.name, c.subtitle, c.phone, c.email]) ||
          (digits.isNotEmpty &&
              c.phone.replaceAll(_notDigit, '').contains(digits)))
        c,
  ];
}

List<ContactClient> searchContactClients(
  List<ContactClient> clients,
  String query,
) => [
  for (final c in clients)
    if (!c.archived &&
        _matches(query, [
          c.name,
          c.address,
          c.email,
          c.phone,
          c.primary?.name ?? '',
          c.primary?.email ?? '',
          c.primary?.phone ?? '',
        ]))
      c,
]..sort((a, b) => _byName(a.name, b.name));

String? clientPersonError({required String? clientId, required String name}) {
  if (clientId == null) return 'Выберите клиента';
  return name.trim().isEmpty ? 'Укажите имя контакта' : null;
}

int _compareExtensions(String a, String b) {
  final left = _chunks.allMatches(a).map((m) => m[0]!).toList();
  final right = _chunks.allMatches(b).map((m) => m[0]!).toList();
  for (var i = 0; i < left.length && i < right.length; i++) {
    final x = int.tryParse(left[i]);
    final y = int.tryParse(right[i]);
    final order = x != null && y != null
        ? x.compareTo(y)
        : left[i].compareTo(right[i]);
    if (order != 0) return order;
  }
  final order = left.length.compareTo(right.length);
  return order == 0 ? a.compareTo(b) : order;
}

List<InternalExtension> visibleExtensions(
  List<InternalExtension> rows,
  String query,
) => [
  for (final row in rows)
    if (_matches(query, [row.fullName, row.extension])) row,
]..sort((a, b) => _compareExtensions(a.extension, b.extension));

String? extensionError({required String fullName, required String extension}) {
  if (fullName.trim().isEmpty) return 'Укажите ФИО сотрудника';
  return extension.trim().isEmpty ? 'Укажите внутренний номер' : null;
}
