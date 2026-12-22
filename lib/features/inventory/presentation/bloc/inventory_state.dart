import 'package:equatable/equatable.dart';

import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';

class InventoryState extends Equatable {
  const InventoryState({
    this.access = const InventoryAccess(),
    this.categories = const [],
    this.statuses = inventoryStatusFallback,
    this.people = const [],
    this.items = const [],
    this.counts = const InventoryCounts(),
    this.categoryCounts = const {},
    this.filters = const InventoryFilters(),
    this.loadingCategories = true,
    this.loadingItems = true,
    this.loadingMore = false,
    this.categoriesError,
    this.itemsError,
  });

  final InventoryAccess access;
  final List<InventoryCategory> categories;
  final List<InventoryStatus> statuses;
  final List<InventoryPerson> people;
  final List<InventoryItem> items;
  final InventoryCounts counts;
  final Map<int, int> categoryCounts;
  final InventoryFilters filters;
  final bool loadingCategories;
  final bool loadingItems;
  final bool loadingMore;
  final String? categoriesError;
  final String? itemsError;

  bool get loading => loadingItems || loadingCategories;
  bool get hasMore => items.length < counts.total;

  InventoryCategory? category(int? id) =>
      categories.where((c) => c.id == id).firstOrNull;

  InventoryPerson? person(int? id) =>
      people.where((p) => p.id == id).firstOrNull;

  String statusLabel(String value) =>
      statuses.where((s) => s.value == value).firstOrNull?.label ?? value;

  InventoryState copyWith({
    List<InventoryCategory>? categories,
    List<InventoryStatus>? statuses,
    List<InventoryPerson>? people,
    List<InventoryItem>? items,
    InventoryCounts? counts,
    Map<int, int>? categoryCounts,
    InventoryFilters? filters,
    bool? loadingCategories,
    bool? loadingItems,
    bool? loadingMore,
    String? Function()? categoriesError,
    String? Function()? itemsError,
  }) => InventoryState(
    access: access,
    categories: categories ?? this.categories,
    statuses: statuses ?? this.statuses,
    people: people ?? this.people,
    items: items ?? this.items,
    counts: counts ?? this.counts,
    categoryCounts: categoryCounts ?? this.categoryCounts,
    filters: filters ?? this.filters,
    loadingCategories: loadingCategories ?? this.loadingCategories,
    loadingItems: loadingItems ?? this.loadingItems,
    loadingMore: loadingMore ?? this.loadingMore,
    categoriesError: categoriesError == null
        ? this.categoriesError
        : categoriesError(),
    itemsError: itemsError == null ? this.itemsError : itemsError(),
  );

  @override
  List<Object?> get props => [
    access,
    categories,
    statuses,
    people,
    items,
    counts,
    categoryCounts,
    filters,
    loadingCategories,
    loadingItems,
    loadingMore,
    categoriesError,
    itemsError,
  ];
}
