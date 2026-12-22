import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/inventory_logic.dart';
import '../domain/inventory_models.dart';
import '../domain/inventory_repository.dart';
import 'inventory_parsers.dart';

const _base = '/api/v1/inventory';
const _categories = '$_base/categories';
const _items = '$_base/items';
const _maxItems = 50000;

class InventoryRepositoryImpl implements InventoryRepository {
  InventoryRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<http.Response> _call(Future<http.Response> request) async {
    try {
      return await request;
    } on ServerException catch (e) {
      throw ServerException(unwrapInventoryError(e.message));
    }
  }

  Future<Object?> _json(Future<http.Response> request) async {
    final body = utf8.decode((await _call(request)).bodyBytes);
    return body.trim().isEmpty ? null : jsonDecode(body);
  }

  Future<InventoryItem> _item(Future<http.Response> request) async =>
      parseInventoryItem(await _json(request)) ??
      (throw const ServerException('Сервер не вернул карточку техники'));

  Future<InventoryCategory> _category(Future<http.Response> request) async =>
      parseInventoryCategory(await _json(request)) ??
      (throw const ServerException('Сервер не вернул категорию'));

  String _one(String uuid) => '$_items/${Uri.encodeComponent(uuid)}';

  @override
  Future<List<InventoryCategory>> categories() async =>
      parseInventoryCategories(await _json(_api.get(_categories)));

  @override
  Future<InventoryCategory> createCategory(String name, String description) =>
      _category(
        _api.post(
          _categories,
          body: {
            'name': name.trim(),
            if (description.trim().isNotEmpty)
              'description': description.trim(),
          },
        ),
      );

  @override
  Future<InventoryCategory> updateCategory(
    int id,
    String name,
    String description,
  ) => _category(
    _api.patch(
      '$_categories/$id',
      body: {'name': name.trim(), 'description': description.trim()},
    ),
  );

  @override
  Future<void> deleteCategory(int id) => _call(_api.delete('$_categories/$id'));

  @override
  Future<List<InventoryStatus>> statuses() async =>
      parseInventoryStatuses(await _json(_api.get('$_items/statuses')));

  @override
  Future<List<InventoryPerson>> people() async => visibleInventoryPeople(
    parseInventoryPeople(await _json(_api.get('/api/v1/users/colleagues'))),
  );

  @override
  Future<InventoryItemsPage> items(InventoryQuery query) async =>
      parseInventoryItems(
        await _json(
          _api.get(
            _items,
            queryParameters: {
              'skip': '${query.skip}',
              'limit': '${query.limit}',
              if (query.categoryId != null)
                'category_id': '${query.categoryId}',
              'status': ?query.status,
              if (query.assignedTo != null)
                'assigned_to_user_id': '${query.assignedTo}',
              'include_archived': '${query.includeArchived}',
            },
          ),
        ),
      );

  @override
  Future<InventoryItemsPage> allItems(InventoryQuery query) async {
    final first = await items(query.at(0, inventoryFetchLimit));
    final all = [...first.items];
    final target = first.counts.total < _maxItems
        ? first.counts.total
        : _maxItems;
    if (first.items.length == inventoryFetchLimit && all.length < target) {
      final offsets = <int>[
        for (var o = all.length; o < target; o += inventoryFetchLimit) o,
      ];
      const batchSize = 6;
      for (var i = 0; i < offsets.length; i += batchSize) {
        final chunk = offsets.sublist(
          i,
          i + batchSize > offsets.length ? offsets.length : i + batchSize,
        );
        final pages = await Future.wait(
          chunk.map((o) => items(query.at(o, inventoryFetchLimit))),
        );
        for (final page in pages) {
          all.addAll(page.items);
          if (page.items.length < inventoryFetchLimit) {
            return InventoryItemsPage(items: all, counts: first.counts);
          }
        }
      }
    }
    return InventoryItemsPage(items: all, counts: first.counts);
  }

  @override
  Future<InventoryItem?> itemByNumber(String number) async {
    final res = await _call(
      _api.get(
        '$_items/by-number/${Uri.encodeComponent(number)}',
        allowErrorStatuses: const {404},
      ),
    );
    return res.statusCode == 404
        ? null
        : parseInventoryItem(jsonDecode(utf8.decode(res.bodyBytes)));
  }

  @override
  Future<InventoryItem> createItem(InventoryItemDraft draft) => _item(
    _api.multipart(
      'POST',
      _items,
      fields: {
        'name': draft.name.trim(),
        'category_id': '${draft.categoryId}',
        'inventory_number': draft.inventoryNumber.trim(),
        'status': draft.status,
        if (draft.description.trim().isNotEmpty)
          'description': draft.description.trim(),
        if (draft.serialNumber.trim().isNotEmpty)
          'serial_number': draft.serialNumber.trim(),
        'equipment_class': ?draft.equipmentClass,
        if (draft.purchaseDate case final date?)
          'purchase_date': inventoryDayToWire(date),
        if (draft.warrantyUntil case final date?)
          'warranty_until': inventoryDayToWire(date),
      },
      fileField: draft.photo == null ? null : 'photo',
      filePath: draft.photo?.path,
      fileName: draft.photo?.name,
    ),
  );

  @override
  Future<InventoryItem> updateItem(
    String uuid,
    InventoryItemDraft draft,
  ) async {
    final updated = await _item(
      _api.patch(
        _one(uuid),
        body: {
          'name': draft.name.trim(),
          'category_id': draft.categoryId,
          'inventory_number': draft.inventoryNumber.trim(),
          'description': draft.description.trim(),
          'serial_number': draft.serialNumber.trim(),
          'equipment_class': draft.equipmentClass,
          'status': draft.status,
          if (draft.purchaseDate case final date?)
            'purchase_date': inventoryDayToWire(date),
          if (draft.warrantyUntil case final date?)
            'warranty_until': inventoryDayToWire(date),
        },
      ),
    );
    final photo = draft.photo;
    if (photo == null) return updated;
    return _item(
      _api.multipart(
        'POST',
        '${_one(uuid)}/photo',
        fields: const {},
        fileField: 'photo',
        filePath: photo.path,
        fileName: photo.name,
      ),
    );
  }

  @override
  Future<InventoryItem> assign(String uuid, int userId) =>
      _item(_api.post('${_one(uuid)}/assign', body: {'user_id': userId}));

  @override
  Future<InventoryItem> unassign(String uuid) =>
      _item(_api.post('${_one(uuid)}/unassign'));

  @override
  Future<InventoryItem> setArchived(String uuid, bool archived) =>
      _item(_api.patch('${_one(uuid)}/archive?is_archived=$archived'));

  @override
  Future<void> deleteItem(String uuid) => _call(_api.delete(_one(uuid)));

  @override
  Future<Uint8List> photo(String path) async {
    final safe = path
        .split('/')
        .where((s) => s.isNotEmpty && s != '.' && s != '..')
        .map(Uri.encodeComponent)
        .join('/');
    return (await _call(_api.getBinary('/api/v1/media/$safe'))).bodyBytes;
  }
}
