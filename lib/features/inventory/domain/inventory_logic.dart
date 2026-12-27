import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

import '../../../core/auth/org_roles.dart';
import 'equipment_score.dart';
import 'inventory_models.dart';

const inventoryPageSize = 24;
const inventoryFetchLimit = 200;
const inventoryPhotoMaxBytes = 10 * 1024 * 1024;
const inventoryPhotoExtensions = ['jpg', 'jpeg', 'png', 'gif', 'webp'];

const _categoryRoles = {'главный администратор', 'администратор', 'it отдел'};
const _editRoles = {..._categoryRoles, 'партнер', 'офис менеджер'};

class InventoryAccess extends Equatable {
  const InventoryAccess({
    this.canEdit = false,
    this.canManageCategories = false,
  });

  factory InventoryAccess.forRole(String? role) {
    final key = normalizeOrgRoleKey(role);
    return InventoryAccess(
      canEdit: _editRoles.contains(key),
      canManageCategories: _categoryRoles.contains(key),
    );
  }

  final bool canEdit;
  final bool canManageCategories;

  @override
  List<Object?> get props => [canEdit, canManageCategories];
}

class InventoryFilters extends Equatable {
  const InventoryFilters({
    this.categoryId,
    this.status,
    this.score,
    this.sort,
    this.assignedTo,
    this.includeArchived = false,
  });

  final int? categoryId;
  final String? status;
  final int? score;
  final ScoreSort? sort;
  final int? assignedTo;
  final bool includeArchived;

  bool get byScore => score != null || sort != null;

  int get extraCount => [
    status,
    score,
    sort,
    assignedTo,
    includeArchived ? true : null,
  ].nonNulls.length;

  bool get isEmpty => categoryId == null && extraCount == 0;

  InventoryFilters withCategory(int? id) => InventoryFilters(
    categoryId: id,
    status: status,
    score: score,
    sort: sort,
    assignedTo: assignedTo,
    includeArchived: includeArchived,
  );

  InventoryQuery get query => InventoryQuery(
    categoryId: categoryId,
    status: status,
    assignedTo: assignedTo,
    includeArchived: includeArchived,
  );

  @override
  List<Object?> get props => [
    categoryId,
    status,
    score,
    sort,
    assignedTo,
    includeArchived,
  ];
}

List<InventoryItem> applyScoreFilters(
  List<InventoryItem> items,
  InventoryFilters filters, [
  DateTime? now,
]) {
  final score = filters.score;
  final sort = filters.sort;
  final matched = [
    for (final item in items)
      if (score == null || item.score(now)?.score == score) item,
  ];
  if (sort == null) return matched;
  final indexed = matched.indexed.toList()
    ..sort((a, b) {
      final order = compareByScore(a.$2, b.$2, sort, now);
      return order == 0 ? a.$1 - b.$1 : order;
    });
  return [for (final (_, item) in indexed) item];
}

String _sortKey(String value) =>
    value.trim().toLowerCase().replaceAll('ё', 'е');

List<InventoryCategory> sortInventoryCategories(
  List<InventoryCategory> categories,
) => [...categories]
  ..sort((a, b) {
    final order = a.sortOrder.compareTo(b.sortOrder);
    return order == 0 ? _sortKey(a.name).compareTo(_sortKey(b.name)) : order;
  });

bool _isHiddenPerson(InventoryPerson person) {
  final login = person.email.trim().toLowerCase().split('@').first;
  return const {'admin', 'info'}.contains(login) ||
      _sortKey(person.name).replaceAll(RegExp(r'\s+'), ' ') ==
          'главный администратор';
}

List<InventoryPerson> visibleInventoryPeople(List<InventoryPerson> people) => [
  for (final p in people)
    if (!_isHiddenPerson(p) && !p.unavailable) p,
]..sort((a, b) => _sortKey(a.label).compareTo(_sortKey(b.label)));

List<InventoryPerson> searchInventoryPeople(
  List<InventoryPerson> people,
  String query,
) {
  final words = _sortKey(query).split(RegExp(r'\s+'));
  return [
    for (final p in people)
      if (words.every(_sortKey('${p.name} ${p.email} ${p.position}').contains))
        p,
  ];
}

String inventoryInitials(String label) {
  final words = label.trim().split(RegExp(r'\s+'));
  return words.take(2).map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();
}

String inventoryDate(DateTime? date, [String empty = '—']) =>
    date == null ? empty : DateFormat('dd.MM.yyyy').format(date);

String inventoryTimestamp(DateTime date) =>
    DateFormat('dd.MM.yyyy, HH:mm:ss').format(date);

String inventoryCount(int n, String one, String few, String many) {
  final tens = n % 100;
  final units = n % 10;
  final word = tens >= 11 && tens <= 14
      ? many
      : units == 1
      ? one
      : units >= 2 && units <= 4
      ? few
      : many;
  return '$n $word';
}

String? inventoryPhotoError(InventoryLocalFile file) {
  final extension = file.name.toLowerCase().split('.').last;
  if (!inventoryPhotoExtensions.contains(extension)) {
    return 'Подойдёт фото JPG, PNG, GIF или WEBP';
  }
  return file.size > inventoryPhotoMaxBytes
      ? 'Фото больше 10 МБ, выберите файл поменьше'
      : null;
}

String? inventoryDraftError({
  required String name,
  required int? categoryId,
  required String inventoryNumber,
}) {
  if (name.trim().isEmpty) return 'Укажите название техники';
  if (categoryId == null) return 'Выберите категорию';
  return inventoryNumber.trim().isEmpty ? 'Укажите инвентарный номер' : null;
}
