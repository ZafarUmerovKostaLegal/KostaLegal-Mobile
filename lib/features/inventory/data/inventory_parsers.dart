import 'dart:convert';

import '../domain/inventory_models.dart';

final _zoned = RegExp(r'(Z|[+-]\d{2}:?\d{2})$');

Map<String, dynamic> inventoryMap(Object? json) =>
    json is Map ? Map<String, dynamic>.from(json) : const {};

Iterable<Map<String, dynamic>> _maps(Object? json) =>
    json is List ? json.whereType<Map>().map(inventoryMap) : const [];

int? _int(Object? value) => switch (value) {
  final int v => v,
  final num v => v.toInt(),
  final String v => int.tryParse(v),
  _ => null,
};

String _text(Object? value) => value is String ? value : '';

String? _nonEmpty(Object? value) {
  final text = _text(value).trim();
  return text.isEmpty ? null : text;
}

DateTime? _day(Object? value) {
  final text = _text(value);
  if (text.length < 10) return null;
  final date = DateTime.tryParse(text.substring(0, 10));
  return date == null ? null : DateTime(date.year, date.month, date.day);
}

DateTime? _moment(Object? value) {
  final text = _nonEmpty(value);
  if (text == null) return null;
  final zoned = _zoned.hasMatch(text) || !text.contains('T');
  return DateTime.tryParse(zoned ? text : '${text}Z')?.toLocal();
}

String inventoryDayToWire(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day).toIso8601String();

InventoryCategory? parseInventoryCategory(Object? json) {
  final m = inventoryMap(json);
  final id = _int(m['id']);
  return id == null
      ? null
      : InventoryCategory(
          id: id,
          name: _text(m['name']),
          description: _text(m['description']),
          sortOrder: _int(m['sort_order']) ?? 0,
        );
}

List<InventoryCategory> parseInventoryCategories(Object? json) => [
  for (final m in _maps(json)) ?parseInventoryCategory(m),
];

List<InventoryStatus> parseInventoryStatuses(Object? json) => [
  for (final m in _maps(json))
    if (_nonEmpty(m['value']) case final value?)
      InventoryStatus(value: value, label: _nonEmpty(m['label']) ?? value),
];

List<InventoryPerson> parseInventoryPeople(Object? json) => [
  for (final p in _maps(json is Map ? json['items'] : json))
    if (_int(p['id']) case final id? when id > 0)
      InventoryPerson(
        id: id,
        name: _text(p['display_name']),
        email: _text(p['email']),
        position: _text(p['position']),
        unavailable: p['is_blocked'] == true || p['is_archived'] == true,
      ),
];

InventoryItem? parseInventoryItem(Object? json) {
  final m = inventoryMap(json);
  final uuid = _nonEmpty(m['uuid']);
  if (uuid == null) return null;
  return InventoryItem(
    id: _int(m['id']) ?? 0,
    uuid: uuid,
    name: _text(m['name']),
    description: _text(m['description']),
    categoryId: _int(m['category_id']) ?? 0,
    photoPath: _nonEmpty(m['photo_path']),
    serialNumber: _text(m['serial_number']),
    inventoryNumber: _text(m['inventory_number']),
    equipmentClass: _nonEmpty(m['equipment_class']),
    status: _text(m['status']),
    assignedTo: _int(m['assigned_to_user_id']),
    assignedAt: _moment(m['assigned_at']),
    purchaseDate: _day(m['purchase_date']),
    warrantyUntil: _day(m['warranty_until']),
    createdAt: _moment(m['created_at']),
    updatedAt: _moment(m['updated_at']),
    archived: m['is_archived'] == true,
  );
}

InventoryItemsPage parseInventoryItems(Object? json) {
  final m = inventoryMap(json);
  final items = [
    for (final i in _maps(json is List ? json : m['items']))
      ?parseInventoryItem(i),
  ];
  int count(String key, bool Function(InventoryItem) test) =>
      _int(m[key]) ?? items.where(test).length;
  return InventoryItemsPage(
    items: items,
    counts: InventoryCounts(
      total: _int(m['total']) ?? items.length,
      inUse: count('in_use_count', (i) => i.status == 'in_use'),
      inStock: count('in_stock_count', (i) => i.status == 'in_stock'),
      archived: count('archived_count', (i) => i.archived),
    ),
  );
}

String unwrapInventoryError(String message) {
  var text = message.trim();
  for (var i = 0; i < 3 && text.startsWith('{'); i++) {
    Object? detail;
    try {
      detail = inventoryMap(jsonDecode(text))['detail'];
    } on FormatException {
      return text;
    }
    if (detail is String) {
      text = detail.trim();
    } else if (detail is List) {
      return detail
          .map((d) => d is Map && d['msg'] != null ? '${d['msg']}' : '$d')
          .join('; ');
    } else {
      return 'Сервис инвентаризации не принял запрос';
    }
  }
  return text;
}
