const equipmentQrCount = 500;
const equipmentQrPerPage = 24;
const _prefix = 'KL-EQ-';
const _origin = 'https://tickets.kostalegal.com';

final _code = RegExp(r'^KL-EQ-(\d{4})$');
final _tagUrl = RegExp(r'/inventory/tag/([^/?#]+)', caseSensitive: false);

String equipmentQrCode(int index) {
  if (index < 1 || index > equipmentQrCount) {
    throw RangeError.range(index, 1, equipmentQrCount);
  }
  return '$_prefix${'$index'.padLeft(4, '0')}';
}

List<String> equipmentQrCodes() =>
    List.generate(equipmentQrCount, (i) => equipmentQrCode(i + 1));

String? parseEquipmentQrCode(String raw) {
  final code = raw.trim().toUpperCase();
  final n = int.tryParse(_code.firstMatch(code)?[1] ?? '') ?? 0;
  return n < 1 || n > equipmentQrCount ? null : code;
}

String? equipmentCodeFromScan(String raw) {
  final tag = _tagUrl.firstMatch(raw)?[1];
  if (tag == null) return parseEquipmentQrCode(raw);
  try {
    return parseEquipmentQrCode(Uri.decodeComponent(tag));
  } on ArgumentError {
    return null;
  }
}

String equipmentQrUrl(String code) => '$_origin/inventory/tag/$code';
