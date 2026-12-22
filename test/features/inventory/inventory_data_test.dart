import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/inventory/data/inventory_parsers.dart';
import 'package:kosta_legal/features/inventory/data/inventory_repository_impl.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_models.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

Map<String, Object?> _item([Map<String, Object?> over = const {}]) => {
  'id': 1,
  'uuid': 'u-1',
  'name': 'Ноутбук',
  'category_id': 4,
  'inventory_number': 'KL-EQ-0001',
  'status': 'in_stock',
  'is_archived': false,
  ...over,
};

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) respond;
  late InventoryRepositoryImpl repository;

  http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: {'content-type': 'application/json'},
  );

  setUp(() {
    requests = [];
    respond = (_) => json(_item());
    final client = ApiClient(
      sessionTokens: _Tokens(),
      gatewayBase: () => 'https://api.test',
      httpClient: MockClient((request) async {
        requests.add(request);
        return respond(request);
      }),
    );
    addTearDown(client.close);
    repository = InventoryRepositoryImpl(apiClient: client);
  });

  Map<String, dynamic> sent() =>
      jsonDecode(requests.last.body) as Map<String, dynamic>;

  group('разбор ответов', () {
    test('даты покупки не сдвигаются часовым поясом', () {
      final item = parseInventoryItem(
        _item({
          'purchase_date': '2025-03-10T00:00:00',
          'warranty_until': '2027-03-10T00:00:00+00:00',
          'created_at': '2026-01-09T10:00:00',
          'assigned_to_user_id': 7,
          'photo_path': '',
        }),
      )!;
      expect(item.purchaseDate, DateTime(2025, 3, 10));
      expect(item.warrantyUntil, DateTime(2027, 3, 10));
      expect(item.createdAt, DateTime.utc(2026, 1, 9, 10).toLocal());
      expect((item.assignedTo, item.photoPath), (7, null));
    });

    test('список понимает и страницу, и голый массив', () {
      final page = parseInventoryItems({
        'items': [_item()],
        'total': 40,
        'in_use_count': 9,
        'in_stock_count': 30,
        'archived_count': 1,
      });
      expect(
        page.counts,
        const InventoryCounts(total: 40, inUse: 9, inStock: 30, archived: 1),
      );
      final plain = parseInventoryItems([
        _item(),
        _item({'uuid': 'u-2', 'status': 'in_use'}),
        {'name': 'без uuid'},
      ]);
      expect(
        plain.counts,
        const InventoryCounts(total: 2, inUse: 1, inStock: 1),
      );
    });

    test('вложенная ошибка шлюза превращается в текст', () {
      expect(
        unwrapInventoryError('{"detail":"Этот инвентарный номер уже занят"}'),
        'Этот инвентарный номер уже занят',
      );
      expect(
        unwrapInventoryError('{"detail":[{"msg":"a"},{"msg":"b"}]}'),
        'a; b',
      );
      expect(unwrapInventoryError('Просто текст'), 'Просто текст');
      expect(unwrapInventoryError('{сломано'), '{сломано');
    });
  });

  test('фильтры уходят параметрами запроса', () async {
    respond = (_) => json({'items': <Object>[], 'total': 0});
    await repository.items(
      const InventoryQuery(
        skip: 24,
        categoryId: 3,
        status: 'repair',
        assignedTo: 7,
        includeArchived: true,
      ),
    );
    expect(requests.single.url.path, '/api/v1/inventory/items');
    expect(requests.single.url.queryParameters, {
      'skip': '24',
      'limit': '24',
      'category_id': '3',
      'status': 'repair',
      'assigned_to_user_id': '7',
      'include_archived': 'true',
    });
  });

  test('полная выборка собирается страницами по 200', () async {
    respond = (request) {
      final skip = int.parse(request.url.queryParameters['skip']!);
      final size = skip == 0 ? 200 : 30;
      return json({
        'items': [
          for (var i = 0; i < size; i++) _item({'uuid': 'u-${skip + i}'}),
        ],
        'total': 230,
      });
    };
    final page = await repository.allItems(const InventoryQuery());
    expect(page.items.length, 230);
    expect(page.items.last.uuid, 'u-229');
    expect(requests.map((r) => r.url.queryParameters['skip']), ['0', '200']);
  });

  test('категории: создание, правка и удаление', () async {
    respond = (_) => json({'id': 5, 'name': 'Телефоны'});
    await repository.createCategory(' Телефоны ', ' ');
    expect(sent(), {'name': 'Телефоны'});
    await repository.updateCategory(5, 'Телефоны', '');
    expect(requests.last.method, 'PATCH');
    expect(sent(), {'name': 'Телефоны', 'description': ''});
    respond = (_) => http.Response('', 204);
    await repository.deleteCategory(5);
    expect(requests.last.url.path, '/api/v1/inventory/categories/5');
  });

  test('неизвестный QR — это null, а не ошибка', () async {
    respond = (_) => json({'detail': 'Item not found'}, 404);
    expect(await repository.itemByNumber('KL-EQ-0009'), isNull);
    expect(
      requests.single.url.path,
      '/api/v1/inventory/items/by-number/KL-EQ-0009',
    );
  });

  test('новая техника отправляется формой вместе с фото', () async {
    final dir = await Directory.systemTemp.createTemp('inventory');
    addTearDown(() => dir.delete(recursive: true));
    final photo = File('${dir.path}/a.png')..writeAsBytesSync([1, 2, 3]);
    await repository.createItem(
      InventoryItemDraft(
        name: ' Ноутбук ',
        categoryId: 4,
        inventoryNumber: ' KL-EQ-0001 ',
        equipmentClass: 'A',
        purchaseDate: DateTime(2025, 3, 10),
        photo: InventoryLocalFile(path: photo.path, name: 'a.png'),
      ),
    );
    final body = latin1.decode(requests.single.bodyBytes);
    expect(requests.single.method, 'POST');
    expect(body, contains('name="inventory_number"\r\n\r\nKL-EQ-0001\r\n'));
    expect(body, contains('name="equipment_class"\r\n\r\nA'));
    expect(body, contains('2025-03-10T00:00:00.000Z'));
    expect(body, contains('name="photo"; filename="a.png"'));
    expect(body, isNot(contains('serial_number')));
  });

  test('правка шлёт пустые заметки и снятую оценку, затем фото', () async {
    final dir = await Directory.systemTemp.createTemp('inventory');
    addTearDown(() => dir.delete(recursive: true));
    final photo = File('${dir.path}/b.png')..writeAsBytesSync([1]);
    await repository.updateItem(
      'u-1',
      InventoryItemDraft(
        name: 'Ноутбук',
        categoryId: 4,
        inventoryNumber: 'n',
        photo: InventoryLocalFile(path: photo.path, name: 'b.png'),
      ),
    );
    final patch = jsonDecode(requests.first.body) as Map<String, dynamic>;
    expect(patch['description'], '');
    expect(patch['serial_number'], '');
    expect(patch, containsPair('equipment_class', null));
    expect(patch.containsKey('purchase_date'), isFalse);
    expect(requests.last.url.path, '/api/v1/inventory/items/u-1/photo');
  });

  test('закрепление, открепление, архив и удаление', () async {
    await repository.assign('u-1', 7);
    expect(requests.last.url.path, '/api/v1/inventory/items/u-1/assign');
    expect(sent(), {'user_id': 7});
    await repository.unassign('u-1');
    expect(requests.last.url.path, '/api/v1/inventory/items/u-1/unassign');
    await repository.setArchived('u-1', false);
    expect(requests.last.method, 'PATCH');
    expect(requests.last.url.query, 'is_archived=false');
    respond = (_) => http.Response('', 204);
    await repository.deleteItem('u-1');
    expect(requests.last.method, 'DELETE');
  });

  test('занятый номер показывается человеческим текстом', () {
    respond = (_) =>
        json({'detail': '{"detail":"Этот инвентарный номер уже занят"}'}, 409);
    expect(
      repository.assign('u-1', 7),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          'Этот инвентарный номер уже занят',
        ),
      ),
    );
  });

  test('путь фото очищается от выхода наверх', () async {
    respond = (_) => http.Response.bytes([1, 2], 200);
    await repository.photo('/inventory/../a b.png');
    expect(requests.single.url.path, '/api/v1/media/inventory/a%20b.png');
  });
}
