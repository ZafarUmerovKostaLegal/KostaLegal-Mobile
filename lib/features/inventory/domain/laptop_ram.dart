import 'inventory_models.dart';

RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

final _laptop = _re('ноутбук');

final _soldered = [
  'envy',
  'spectre',
  'omnibook',
  'macbook',
  'surface',
  r'\bxps\s*13\b',
  r'yoga\s*(slim|[79])\b',
  r'ideapad\s*slim',
  'a515-58',
  'pavilion.*x360',
  r'\bx360\b',
  r'x1\s*carbon',
  't14s',
  r'elitebook\s*x\b',
].map(_re).toList();

final _upgradeable = [
  'thinkpad',
  r'\b20td',
  'probook',
  'elitebook',
  'latitude',
  'vostro',
  'thinkbook',
  'a515-57',
  'a515-56',
  'a515-55',
  'a515-54',
  'a515-52',
].map(_re).toList();

final _ramRu = _re(r'озу[:\s]*(\d+(?:[.,]\d+)?)\s*гб');
final _ramEn = _re(r'ram[:\s]*(\d+(?:[.,]\d+)?)\s*gb');
final _lpddr = _re('lpddr');
final _sodimm = _re('sodimm');
final _solderedNote = _re(r'распаян|soldered|on-?board memory|память на плате');
final _slotNote = _re('sodimm|слот');
final _explicitSlot = _re(
  r'sodimm|so-dimm|слот(?:а|ов)?\s*(озу|памяти|ram)|можно добавить озу|upgradeable ram',
);
final _lenovo = _re('lenovo');
final _pf3h = _re('pf3h');

double? parseRamGb(String text) {
  final m = _ramRu.firstMatch(text) ?? _ramEn.firstMatch(text);
  return m == null ? null : double.tryParse(m[1]!.replaceAll(',', '.'));
}

String _gb(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : '$value'.replaceAll('.', ',');

String? laptopRamHint(InventoryItem item, String? categoryName) {
  if (!_laptop.hasMatch(categoryName ?? '')) return null;
  final notes = item.description;
  final text = [
    item.name,
    notes,
    item.serialNumber,
    item.inventoryNumber,
  ].where((v) => v.isNotEmpty).join('\n');

  if (_lpddr.hasMatch(notes) && !_sodimm.hasMatch(notes)) return null;
  if (_solderedNote.hasMatch(notes) && !_slotNote.hasMatch(notes)) return null;
  if (_soldered.any((p) => p.hasMatch(text))) return null;

  final slot =
      _explicitSlot.hasMatch(text) ||
      _upgradeable.any((p) => p.hasMatch(text)) ||
      (_lenovo.hasMatch(text) && _pf3h.hasMatch(text));
  if (!slot) return null;

  final gb = parseRamGb(notes);
  final now = gb == null ? '' : 'Сейчас ≈ ${_gb(gb)} ГБ. ';
  return '$nowВ этой модели есть слот SODIMM — планку можно добавить или заменить.';
}
