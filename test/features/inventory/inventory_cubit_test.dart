import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/inventory/domain/equipment_score.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_card.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_logic.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_models.dart';
import 'package:kosta_legal/features/inventory/presentation/bloc/inventory_cubit.dart';
import 'package:kosta_legal/features/inventory/presentation/bloc/inventory_tag_cubit.dart';

import 'inventory_test_support.dart';

class _SlowRepository extends FakeInventoryRepository {
  _SlowRepository() : super();

  final gates = <int?, Completer<void>>{};

  @override
  Future<InventoryItemsPage> items(InventoryQuery query) async {
    final page = await super.items(query);
    await gates[query.categoryId]?.future;
    return page;
  }
}

class _LatePeopleRepository extends FakeInventoryRepository {
  final gate = Completer<void>();

  @override
  Future<List<InventoryPerson>> people() async {
    await gate.future;
    return super.people();
  }
}

List<InventoryItem> _many(int count) => [
  for (var i = 0; i < count; i++)
    testItem(uuid: 'm$i', name: 'Позиция $i', number: 'N-$i'),
];

const _draft = InventoryItemDraft(
  name: 'Новый ноутбук',
  categoryId: 1,
  inventoryNumber: 'KL-EQ-0100',
);

void main() {
  late FakeInventoryRepository repository;
  late FakeInventoryExporter exporter;

  setUp(() {
    repository = FakeInventoryRepository();
    exporter = FakeInventoryExporter();
  });

  InventoryCubit build({
    String? role = 'IT отдел',
    FakeInventoryRepository? source,
  }) {
    final cubit = InventoryCubit(
      repository: source ?? repository,
      exporter: exporter,
      role: role,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  group('loading', () {
    test('fills categories, people, items and counters', () async {
      final cubit = build();
      await cubit.load();

      expect(cubit.state.categories, hasLength(3));
      expect(cubit.state.people, hasLength(2));
      expect(cubit.state.items, hasLength(4));
      expect(cubit.state.counts.total, 4);
      expect(cubit.state.counts.inUse, 2);
      expect(cubit.state.loading, isFalse);
      expect(repository.calls, isNot(contains('allItems')));
    });

    test('slow people do not roll back what has already loaded', () async {
      final source = _LatePeopleRepository();
      final cubit = build(source: source);
      final loading = cubit.load();
      await pumpEventQueue();
      expect(cubit.state.categories, hasLength(3));

      source.gate.complete();
      await loading;

      expect(cubit.state.categories, hasLength(3));
      expect(cubit.state.items, hasLength(4));
      expect(cubit.state.people, hasLength(2));
      expect(cubit.state.loading, isFalse);
    });

    test('a role without editing does not request people', () async {
      final cubit = build(role: 'Юрист');
      await cubit.load();

      expect(cubit.state.access.canEdit, isFalse);
      expect(repository.calls, isNot(contains('people')));
      expect(cubit.state.items, hasLength(4));
    });

    test('an error is shown and cleared by a retry', () async {
      repository.failure = const ServerException('Сервер недоступен');
      final cubit = build();
      await cubit.load();
      expect(cubit.state.itemsError, 'Сервер недоступен');
      expect(cubit.state.categoriesError, 'Сервер недоступен');
      expect(cubit.state.loading, isFalse);

      repository.failure = null;
      await cubit.load();
      expect(cubit.state.itemsError, isNull);
      expect(cubit.state.categoriesError, isNull);
      expect(cubit.state.items, hasLength(4));
    });

    test('category totals are counted only once they are needed', () async {
      final cubit = build();
      await cubit.load();
      expect(cubit.state.categoryCounts, isEmpty);

      await cubit.openCategories();
      expect(cubit.state.categoryCounts, {1: 2, 2: 1, 3: 1});

      await cubit.openCategories();
      expect(repository.calls.where((c) => c == 'allItems'), hasLength(1));
    });
  });

  group('paging', () {
    test('loads the next portion until everything is shown', () async {
      repository.store = _many(inventoryPageSize + 5);
      final cubit = build();
      await cubit.load();
      expect(cubit.state.items, hasLength(inventoryPageSize));
      expect(cubit.state.hasMore, isTrue);

      await cubit.loadMore();
      expect(cubit.state.items, hasLength(inventoryPageSize + 5));
      expect(cubit.state.hasMore, isFalse);

      final requests = repository.queries.length;
      await cubit.loadMore();
      expect(repository.queries, hasLength(requests));
    });

    test('items shifted between pages are not repeated', () async {
      repository.store = _many(inventoryPageSize + 2);
      final cubit = build();
      await cubit.load();
      repository.store = [
        testItem(uuid: 'fresh', name: 'Новая'),
        ...repository.store,
      ];
      await cubit.loadMore();

      final ids = cubit.state.items.map((i) => i.uuid).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('score sorting looks at every item, not at the first page', () async {
      repository.store = [
        ..._many(inventoryPageSize + 10),
        testItem(
          uuid: 'best',
          name: 'Новинка',
          purchaseDate: DateTime.now().subtract(const Duration(days: 10)),
        ),
      ];
      final cubit = build();
      await cubit.load();
      await cubit.setFilters(const InventoryFilters(sort: ScoreSort.desc));

      expect(cubit.state.items.first.uuid, 'best');
      expect(cubit.state.items, hasLength(inventoryPageSize));
      await cubit.loadMore();
      expect(cubit.state.items, hasLength(inventoryPageSize + 11));
    });
  });

  group('filters', () {
    test('are sent to the server', () async {
      final cubit = build();
      await cubit.load();
      await cubit.setFilters(
        const InventoryFilters(categoryId: 1, status: 'in_use', assignedTo: 7),
      );

      expect(repository.queries.last.categoryId, 1);
      expect(repository.queries.last.status, 'in_use');
      expect(repository.queries.last.assignedTo, 7);
      expect(cubit.state.items.single.uuid, 'probook');
    });

    test('the same filters do not reload the list', () async {
      final cubit = build();
      await cubit.load();
      final requests = repository.queries.length;
      await cubit.setFilters(const InventoryFilters());
      expect(repository.queries, hasLength(requests));
    });

    test('a late answer for old filters is ignored', () async {
      final source = _SlowRepository()..gates[1] = Completer<void>();
      final cubit = build(source: source);
      await cubit.load();
      final old = cubit.setFilters(const InventoryFilters(categoryId: 1));
      await cubit.setFilters(const InventoryFilters(categoryId: 2));
      source.gates[1]!.complete();
      await old;

      expect(cubit.state.filters.categoryId, 2);
      expect(cubit.state.items.single.uuid, 'dell');
    });
  });

  group('changes', () {
    test('creating an item refreshes the list', () async {
      final cubit = build();
      await cubit.load();
      final result = await cubit.saveItem(_draft);
      await pumpEventQueue();

      expect(result.error, isNull);
      expect(result.value!.name, 'Новый ноутбук');
      expect(cubit.state.items.first.uuid, 'new');
    });

    test('editing goes to the same item', () async {
      final cubit = build();
      await cubit.load();
      await cubit.saveItem(_draft, uuid: 'dell');
      expect(repository.calls, contains('updateItem dell'));
    });

    test('assigning, returning and archiving change the item', () async {
      final cubit = build();
      await cubit.load();

      expect((await cubit.assign('dell', 7)).value!.assignedTo, 7);
      expect((await cubit.unassign('dell')).value!.assignedTo, isNull);
      expect((await cubit.setArchived('dell', true)).value!.archived, isTrue);
      await pumpEventQueue();
      expect(cubit.state.items.map((i) => i.uuid), isNot(contains('dell')));
    });

    test('a refusal keeps the list and returns the reason', () async {
      final cubit = build();
      await cubit.load();
      repository.failure = const ServerException('Недостаточно прав');

      expect(await cubit.deleteItem('dell'), 'Недостаточно прав');
      expect((await cubit.saveItem(_draft)).error, 'Недостаточно прав');
      expect(cubit.state.items, hasLength(4));
      expect(cubit.state.itemsError, isNull);
    });

    test('a removed category disappears from the filter', () async {
      final cubit = build();
      await cubit.load();
      await cubit.setFilters(const InventoryFilters(categoryId: 2));
      expect(await cubit.deleteCategory(2), isNull);

      expect(cubit.state.filters.categoryId, isNull);
      expect(cubit.state.categories.map((c) => c.id), [1, 3]);
      expect(cubit.state.items, hasLength(4));
    });

    test('categories are created and renamed', () async {
      final cubit = build();
      await cubit.load();
      expect(await cubit.saveCategory('Телефоны', ''), isNull);
      expect(cubit.state.categories.map((c) => c.name), contains('Телефоны'));
      expect(await cubit.saveCategory('Экраны', '', id: 2), isNull);
      expect(cubit.state.category(2)!.name, 'Экраны');
    });
  });

  group('files', () {
    test('a photo is downloaded once, a failed one is retried', () async {
      final cubit = build();
      await cubit.photo('a.png');
      await cubit.photo('a.png');
      expect(repository.calls.where((c) => c == 'photo a.png'), hasLength(1));

      repository.failure = const ServerException('Нет файла');
      await expectLater(cubit.photo('b.png'), throwsA(isA<ServerException>()));
      repository.failure = null;
      expect(await cubit.photo('b.png'), testPng);
    });

    test('the card gets the photo except for plain text', () async {
      final cubit = build();
      await cubit.load();
      final item = testItem(photoPath: 'a.png');

      await cubit.exportCard(item, InventoryCardFormat.pdf);
      expect(exporter.lastPhoto, testPng);
      await cubit.exportCard(item, InventoryCardFormat.txt);
      expect(exporter.lastPhoto, isNull);
    });

    test('the card is built even when the photo is missing', () async {
      final cubit = build();
      repository.failure = const ServerException('Нет файла');
      final result = await cubit.exportCard(
        testItem(photoPath: 'a.png'),
        InventoryCardFormat.docx,
      );
      expect(result.error, isNull);
      expect(exporter.lastPhoto, isNull);
    });

    test('the sheet needs a category and takes all its items', () async {
      repository.store = _many(inventoryPageSize + 5);
      final cubit = build();
      await cubit.load();
      expect((await cubit.exportCategory()).error, contains('категорию'));

      await cubit.setFilters(const InventoryFilters(categoryId: 1));
      expect((await cubit.exportCategory()).value!.name, 'sheet.xlsx');
      expect(exporter.calls, ['sheet Ноутбуки ${inventoryPageSize + 5}']);
      expect(exporter.lastSheet!.assigneeLabel(7), 'Иван Петров');
      expect(exporter.lastSheet!.assigneeLabel(99), '99');
    });
  });

  group('sticker', () {
    InventoryTagCubit tag(String code, {String? role = 'IT отдел'}) {
      final cubit = InventoryTagCubit(
        repository: repository,
        rawCode: code,
        role: role,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('opens the item by its number', () async {
      final cubit = tag('kl-eq-0012');
      expect(cubit.state.loading, isTrue);
      await cubit.load();

      expect(cubit.state.item!.uuid, 'probook');
      expect(cubit.state.categoryName, 'Ноутбуки');
      expect(cubit.state.statusLabel, 'В использовании');
    });

    test('a foreign code is not requested', () async {
      final cubit = tag('что-то');
      await cubit.load();
      expect(cubit.state.code, isNull);
      expect(cubit.state.loading, isFalse);
      expect(repository.calls, isEmpty);
    });

    test('shows a load error', () async {
      repository.failure = const ServerException('Сервер недоступен');
      final cubit = tag('KL-EQ-0012');
      await cubit.load();
      expect(cubit.state.error, 'Сервер недоступен');
      expect(cubit.state.loading, isFalse);
    });

    test('a free sticker becomes a new item', () async {
      final cubit = tag('KL-EQ-0400');
      await cubit.load();
      expect(cubit.state.item, isNull);
      expect(cubit.state.canAdd, isTrue);

      await cubit.create(
        name: ' ',
        categoryId: 1,
        serialNumber: '',
        status: 'in_stock',
      );
      expect(cubit.state.formError, isNotNull);
      expect(repository.lastDraft, isNull);

      await cubit.create(
        name: 'Монитор',
        categoryId: 2,
        serialNumber: 'SN',
        status: 'in_stock',
      );
      expect(cubit.state.formError, isNull);
      expect(cubit.state.item!.name, 'Монитор');
      expect(repository.lastDraft!.inventoryNumber, 'KL-EQ-0400');
    });

    test('a viewer cannot add items', () {
      expect(tag('KL-EQ-0400', role: 'Юрист').state.canAdd, isFalse);
    });
  });
}
