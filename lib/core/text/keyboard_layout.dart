const _en =
    '`qwertyuiop[]asdfghjkl;\'zxcvbnm,./~QWERTYUIOP{}ASDFGHJKL:"ZXCVBNM<>?@#\$^&';
const _ru =
    'ёйцукенгшщзхъфывапролджэячсмитьбю.ЁЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,"№;:?';

final _enToRu = {for (var i = 0; i < _en.length; i++) _en[i]: _ru[i]};
final _ruToEn = {for (var i = 0; i < _en.length; i++) _ru[i]: _en[i]};

String _swap(String text, Map<String, String> keys) =>
    text.split('').map((char) => keys[char] ?? char).join();

String _fold(String text) => text.toLowerCase().replaceAll('ё', 'е');

List<String> searchVariants(String query) {
  final typed = query.trim().toLowerCase();
  if (typed.isEmpty) return const [];
  return {
    _fold(typed),
    _fold(_swap(typed, _enToRu)),
    _fold(_swap(typed, _ruToEn)),
  }.toList();
}

bool matchesSearch(String text, List<String> variants) {
  if (variants.isEmpty) return true;
  final folded = _fold(text);
  return variants.any(folded.contains);
}

List<T> searchAnyLayout<T>(String query, List<T> Function(String query) find) {
  final found = find(query);
  if (query.trim().isEmpty) return found;
  return {
    ...found,
    for (final variant in searchVariants(query)) ...find(variant),
  }.toList();
}
