import 'package:equatable/equatable.dart';

import 'equipment_score.dart';
import 'inventory_logic.dart';
import 'inventory_models.dart';
import 'laptop_ram.dart';
import 'monitor_specs.dart';

const inventoryCardTitle = 'Kosta Legal — карточка техники';

enum InventoryCardFormat {
  pdf('PDF', 'С фото', 'pdf'),
  docx('Word', 'С фото', 'docx'),
  txt('TXT', 'Только текст', 'txt');

  const InventoryCardFormat(this.label, this.hint, this.extension);

  final String label;
  final String hint;
  final String extension;
}

class InventoryCardInput {
  const InventoryCardInput({
    required this.item,
    required this.statusLabel,
    this.categoryName,
    this.assigneeLabel,
  });

  final InventoryItem item;
  final String statusLabel;
  final String? categoryName;
  final String? assigneeLabel;
}

class InventoryCard extends Equatable {
  const InventoryCard({
    required this.title,
    required this.fields,
    required this.monitor,
    required this.withoutVesa,
    required this.notes,
  });

  final String title;
  final List<(String, String)> fields;
  final List<String> monitor;
  final bool withoutVesa;
  final String notes;

  @override
  List<Object?> get props => [title, fields, monitor, withoutVesa, notes];
}

String _dash(String? value) {
  final text = value?.trim() ?? '';
  return text.isEmpty ? '—' : text;
}

String inventoryScoreText(EquipmentScore score) {
  final how = score.exact
      ? 'по дате покупки'
      : 'приблизительно, дата покупки не указана';
  return '${score.short} — ${score.tier.summary} ($how)';
}

InventoryCard buildInventoryCard(InventoryCardInput input, [DateTime? now]) {
  final item = input.item;
  final score = item.score(now);
  final ram = laptopRamHint(item, input.categoryName);
  final monitor = isMonitorCategory(input.categoryName)
      ? parseMonitorDescription(item.description)
      : null;
  return InventoryCard(
    title: item.name,
    fields: [
      ('Статус', '${input.statusLabel}${item.archived ? ' (в архиве)' : ''}'),
      ('Категория', _dash(input.categoryName)),
      ('Оценка техники', score == null ? '—' : inventoryScoreText(score)),
      if (ram != null) ('ОЗУ', ram),
      ('Инв. номер', item.inventoryNumber),
      ('Серийный номер', _dash(item.serialNumber)),
      ('Закреплено за', _dash(input.assigneeLabel)),
      if (item.assignedAt != null)
        ('Дата закрепления', inventoryDate(item.assignedAt)),
      ('Дата покупки', inventoryDate(item.purchaseDate)),
      ('Гарантия до', inventoryDate(item.warrantyUntil)),
      ('Добавлена', inventoryDate(item.createdAt)),
      ('Обновлена', inventoryDate(item.updatedAt)),
      ('UUID', item.uuid),
    ],
    monitor: monitor?.specs.summary ?? const [],
    withoutVesa: monitor?.specs.vesa == false,
    notes: (monitor?.notes ?? item.description).trim(),
  );
}

String buildInventoryCardText(InventoryCardInput input, DateTime now) {
  final card = buildInventoryCard(input, now);
  final photo = input.item.photoPath;
  final rule = '-' * 28;
  return '${[
    inventoryCardTitle,
    '=' * 40,
    'Название: ${card.title}',
    for (final (label, value) in card.fields) '$label: $value',
    if (card.monitor.isNotEmpty) ...['', 'Характеристики монитора', rule, for (final chip in card.monitor) '• $chip', if (card.withoutVesa) '• Без крепления VESA'],
    if (card.notes.isNotEmpty) ...['', 'Описание / Заметки', rule, card.notes],
    if (photo != null) ...['', 'Фото', rule, 'В TXT фото не встраивается. Выберите PDF или Word, чтобы скачать '
        'карточку с изображением.', 'Путь: $photo'],
    '',
    'Сформировано: ${inventoryTimestamp(now)}',
  ].join('\n')}\n';
}

String _safe(String raw, int max, String fallback) {
  final clean = raw
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F-\x9F]+'), '_')
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll(RegExp('_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  if (clean.isEmpty) return fallback;
  return clean.length > max ? clean.substring(0, max) : clean;
}

String inventoryCardFileStem(InventoryItem item) =>
    _safe('${item.inventoryNumber}_${item.name}', 96, 'inventory_item');

class InventorySheetInput {
  const InventorySheetInput({
    required this.categoryName,
    required this.items,
    required this.statusLabel,
    required this.assigneeLabel,
  });

  final String categoryName;
  final List<InventoryItem> items;
  final String Function(String status) statusLabel;
  final String Function(int? userId) assigneeLabel;
}

const inventorySheetColumns = <(String, double)>[
  ('Название', 28),
  ('Инв. номер', 14),
  ('Серийный номер', 18),
  ('Статус', 14),
  ('Оценка', 10),
  ('Оценка (пояснение)', 28),
  ('Закреплено за', 22),
  ('Дата закрепления', 14),
  ('Дата покупки', 14),
  ('Гарантия до', 14),
  ('Характеристики', 32),
  ('Описание / Заметки', 36),
  ('ОЗУ', 28),
  ('Архив', 8),
  ('Добавлена', 12),
  ('Обновлена', 12),
  ('UUID', 36),
];

String inventorySheetFileName(String category, DateTime now) {
  final date = now.toIso8601String().substring(0, 10);
  return 'inventory_${_safe(category, 64, 'category')}_$date.xlsx';
}

List<List<String>> buildInventorySheetRows(
  InventorySheetInput input, [
  DateTime? now,
]) {
  final isMonitor = isMonitorCategory(input.categoryName);
  return [
    for (final item in input.items)
      _sheetRow(
        item,
        input,
        item.score(now),
        isMonitor ? parseMonitorDescription(item.description) : null,
      ),
  ];
}

List<String> _sheetRow(
  InventoryItem item,
  InventorySheetInput input,
  EquipmentScore? score,
  MonitorDescription? monitor,
) => [
  item.name,
  item.inventoryNumber,
  item.serialNumber.trim(),
  input.statusLabel(item.status),
  score?.short ?? '',
  score == null
      ? ''
      : '${score.tier.summary}${score.exact ? '' : ' (приблизительно)'}',
  input.assigneeLabel(item.assignedTo),
  inventoryDate(item.assignedAt),
  inventoryDate(item.purchaseDate),
  inventoryDate(item.warrantyUntil),
  [
    ...?monitor?.specs.summary,
    if (monitor?.specs.vesa == false) 'без VESA',
  ].join(', '),
  (monitor?.notes ?? item.description).trim(),
  laptopRamHint(item, input.categoryName) ?? '',
  item.archived ? 'да' : 'нет',
  inventoryDate(item.createdAt),
  inventoryDate(item.updatedAt),
  item.uuid,
];
