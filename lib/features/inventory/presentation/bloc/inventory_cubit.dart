import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/inventory_card.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../../domain/inventory_repository.dart';
import 'inventory_state.dart';

const _photoCacheSize = 60;

typedef InventoryResult<T> = ({T? value, String? error});

class InventoryCubit extends Cubit<InventoryState> {
  InventoryCubit({
    required InventoryRepository repository,
    required InventoryExporter exporter,
    String? role,
  }) : _repository = repository,
       _exporter = exporter,
       super(InventoryState(access: InventoryAccess.forRole(role)));

  final InventoryRepository _repository;
  final InventoryExporter _exporter;
  final _photos = <String, Future<Uint8List>>{};
  List<InventoryItem>? _scored;
  int _request = 0;
  bool _countsWanted = false;

  void _emit(InventoryState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load() async {
    await Future.wait([
      _loadCategories(),
      _loadStatuses(),
      _loadPeople(),
      _loadItems(),
      _loadCategoryCounts(),
    ]);
  }

  Future<void> _loadStatuses() async {
    try {
      final statuses = await _repository.statuses();
      if (statuses.isNotEmpty) _emit(state.copyWith(statuses: statuses));
    } catch (_) {}
  }

  Future<void> _loadPeople() async {
    if (!state.access.canEdit) return;
    try {
      final people = await _repository.people();
      _emit(state.copyWith(people: people));
    } catch (_) {}
  }

  Future<void> _loadCategories() async {
    _emit(state.copyWith(loadingCategories: true, categoriesError: () => null));
    try {
      final categories = sortInventoryCategories(
        await _repository.categories(),
      );
      _emit(state.copyWith(categories: categories, loadingCategories: false));
    } catch (e) {
      _emit(
        state.copyWith(
          loadingCategories: false,
          categoriesError: () => userErrorText(e),
        ),
      );
    }
  }

  Future<void> openCategories() async {
    if (_countsWanted) return;
    _countsWanted = true;
    await _loadCategoryCounts();
  }

  Future<void> _loadCategoryCounts() async {
    if (!_countsWanted) return;
    try {
      final all = await _repository.allItems(const InventoryQuery());
      final counts = <int, int>{};
      for (final item in all.items) {
        counts.update(item.categoryId, (n) => n + 1, ifAbsent: () => 1);
      }
      _emit(state.copyWith(categoryCounts: counts));
    } catch (_) {}
  }

  Future<InventoryItemsPage> _fetch(InventoryFilters filters, int size) async {
    if (!filters.byScore) {
      _scored = null;
      return _repository.items(filters.query.at(0, size));
    }
    final all = await _repository.allItems(filters.query);
    final matched = applyScoreFilters(all.items, filters);
    _scored = matched;
    return InventoryItemsPage(
      items: matched.take(size).toList(),
      counts: InventoryCounts(
        total: matched.length,
        inUse: all.counts.inUse,
        inStock: all.counts.inStock,
        archived: all.counts.archived,
      ),
    );
  }

  Future<void> _loadItems({bool keepLength = false}) async {
    final request = ++_request;
    final filters = state.filters;
    final size = keepLength
        ? state.items.length.clamp(inventoryPageSize, inventoryFetchLimit)
        : inventoryPageSize;
    _emit(
      state.copyWith(
        loadingItems: true,
        loadingMore: false,
        itemsError: () => null,
      ),
    );
    try {
      final page = await _fetch(filters, size);
      if (request != _request) return;
      _emit(
        state.copyWith(
          items: page.items,
          counts: page.counts,
          loadingItems: false,
        ),
      );
    } catch (e) {
      if (request != _request) return;
      _emit(
        state.copyWith(
          items: const [],
          counts: const InventoryCounts(),
          loadingItems: false,
          itemsError: () => userErrorText(e),
        ),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loadingItems || state.loadingMore || !state.hasMore) return;
    final scored = _scored;
    if (scored != null) {
      _emit(
        state.copyWith(
          items: scored.take(state.items.length + inventoryPageSize).toList(),
        ),
      );
      return;
    }
    final request = _request;
    _emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repository.items(
        state.filters.query.at(state.items.length, inventoryPageSize),
      );
      if (request != _request) return;
      final known = {for (final item in state.items) item.uuid};
      final fresh = [
        for (final item in page.items)
          if (!known.contains(item.uuid)) item,
      ];
      final items = [...state.items, ...fresh];
      _emit(
        state.copyWith(
          items: items,
          counts: fresh.isEmpty
              ? InventoryCounts(
                  total: items.length,
                  inUse: page.counts.inUse,
                  inStock: page.counts.inStock,
                  archived: page.counts.archived,
                )
              : page.counts,
          loadingMore: false,
        ),
      );
    } catch (e) {
      if (request != _request) return;
      _emit(
        state.copyWith(loadingMore: false, itemsError: () => userErrorText(e)),
      );
    }
  }

  Future<void> setFilters(InventoryFilters filters) async {
    if (filters == state.filters) return;
    _emit(state.copyWith(filters: filters, items: const []));
    await _loadItems();
  }

  Future<InventoryResult<T>> _run<T>(Future<T> Function() action) async {
    try {
      return (value: await action(), error: null);
    } catch (e) {
      return (value: null, error: userErrorText(e));
    }
  }

  Future<InventoryResult<T>> _change<T>(Future<T> Function() action) async {
    final result = await _run(action);
    if (result.error == null && !isClosed) {
      _loadItems(keepLength: true);
      _loadCategoryCounts();
    }
    return result;
  }

  Future<InventoryResult<InventoryItem>> saveItem(
    InventoryItemDraft draft, {
    String? uuid,
  }) => _change(
    () => uuid == null
        ? _repository.createItem(draft)
        : _repository.updateItem(uuid, draft),
  );

  Future<InventoryResult<InventoryItem>> assign(String uuid, int userId) =>
      _change(() => _repository.assign(uuid, userId));

  Future<InventoryResult<InventoryItem>> unassign(String uuid) =>
      _change(() => _repository.unassign(uuid));

  Future<InventoryResult<InventoryItem>> setArchived(
    String uuid,
    bool archived,
  ) => _change(() => _repository.setArchived(uuid, archived));

  Future<String?> deleteItem(String uuid) async =>
      (await _change(() => _repository.deleteItem(uuid))).error;

  Future<String?> saveCategory(
    String name,
    String description, {
    int? id,
  }) async {
    final result = await _run(
      () => id == null
          ? _repository.createCategory(name, description)
          : _repository.updateCategory(id, name, description),
    );
    if (result.error == null) await _loadCategories();
    return result.error;
  }

  Future<String?> deleteCategory(int id) async {
    final result = await _run(() => _repository.deleteCategory(id));
    if (result.error != null) return result.error;
    if (state.filters.categoryId == id) {
      _emit(state.copyWith(filters: state.filters.withCategory(null)));
    }
    await Future.wait([_loadCategories(), _loadItems(), _loadCategoryCounts()]);
    return null;
  }

  Future<Uint8List> photo(String path) {
    final cached = _photos.remove(path);
    if (cached != null) return _photos[path] = cached;
    if (_photos.length >= _photoCacheSize) _photos.remove(_photos.keys.first);
    final request = _repository.photo(path);
    _photos[path] = request;
    request.then<void>(
      (_) {},
      onError: (_) {
        _photos.remove(path);
      },
    );
    return request;
  }

  InventoryCardInput cardInput(InventoryItem item) => InventoryCardInput(
    item: item,
    statusLabel: state.statusLabel(item.status),
    categoryName: state.category(item.categoryId)?.name,
    assigneeLabel: state.person(item.assignedTo)?.label,
  );

  Future<InventoryResult<InventoryDocument>> exportCard(
    InventoryItem item,
    InventoryCardFormat format,
  ) => _run(() async {
    final path = item.photoPath;
    Uint8List? bytes;
    if (path != null && format != InventoryCardFormat.txt) {
      try {
        bytes = await photo(path);
      } catch (_) {}
    }
    return _exporter.card(cardInput(item), format, photo: bytes);
  });

  Future<InventoryResult<InventoryDocument>> exportCategory() => _run(() async {
    final current = state;
    final category = current.category(current.filters.categoryId);
    if (category == null) {
      throw const ServerException('Сначала выберите категорию в фильтре');
    }
    final page = await _repository.allItems(current.filters.query);
    return _exporter.sheet(
      InventorySheetInput(
        categoryName: category.name,
        items: page.items,
        statusLabel: current.statusLabel,
        assigneeLabel: (id) =>
            id == null ? '' : current.person(id)?.label ?? '$id',
      ),
    );
  });

  Future<InventoryResult<InventoryDocument>> qrStickers() =>
      _run(_exporter.qrStickers);
}
