import 'dart:convert';
import 'dart:typed_data';

import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_card.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_models.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_repository.dart';
import 'package:kosta_legal/features/inventory/presentation/inventory_files.dart';

final testNow = DateTime(2026, 12, 17, 12);

final testPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

InventoryItem testItem({
  String uuid = 'u1',
  String name = 'Техника',
  String number = 'n1',
  int categoryId = 1,
  String description = '',
  String serialNumber = '',
  String? equipmentClass,
  String status = 'in_stock',
  int? assignedTo,
  DateTime? purchaseDate,
  String? photoPath,
  bool archived = false,
}) => InventoryItem(
  id: uuid.hashCode,
  uuid: uuid,
  name: name,
  inventoryNumber: number,
  categoryId: categoryId,
  description: description,
  serialNumber: serialNumber,
  equipmentClass: equipmentClass,
  status: status,
  assignedTo: assignedTo,
  assignedAt: assignedTo == null ? null : DateTime(2026, 5, 12),
  purchaseDate: purchaseDate,
  photoPath: photoPath,
  createdAt: DateTime(2026, 1, 9),
  updatedAt: DateTime(2026, 5, 12),
  archived: archived,
);

class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({
    List<InventoryItem>? items,
    this.categoryList = defaultCategories,
  }) : store = items ?? defaultItems();

  static const defaultCategories = [
    InventoryCategory(
      id: 1,
      name: 'Ноутбуки',
      description: 'Рабочие ноутбуки сотрудников',
    ),
    InventoryCategory(id: 2, name: 'Мониторы', sortOrder: 1),
    InventoryCategory(
      id: 3,
      name: 'Принтеры и МФУ',
      description: 'Общая техника офиса',
      sortOrder: 2,
    ),
  ];

  static List<InventoryItem> defaultItems() => [
    testItem(
      uuid: 'probook',
      name: 'HP ProBook 450 G9',
      number: 'KL-EQ-0012',
      serialNumber: '5CD2310XYZ',
      description: 'ОЗУ: 8 ГБ\nДиск: 512 ГБ\nЗарядка в комплекте',
      status: 'in_use',
      assignedTo: 7,
      purchaseDate: DateTime(2025, 3, 10),
    ),
    testItem(
      uuid: 'dell',
      name: 'Dell UltraSharp 27',
      number: 'KL-EQ-0031',
      categoryId: 2,
      equipmentClass: 'B',
      description:
          '--- монитор ---\nДиагональ: 27"\nРазрешение: 2560×1440\nЧастота: 60 Гц\nПанель: IPS\nРазъёмы: HDMI, DisplayPort, USB-C\nVESA: нет\n---\nСтоит в переговорной',
    ),
    testItem(
      uuid: 'macbook',
      name: 'MacBook Pro 14',
      number: 'NB-0007',
      status: 'in_use',
      assignedTo: 8,
      purchaseDate: DateTime(2026, 8, 1),
    ),
    testItem(
      uuid: 'canon',
      name: 'Canon i-SENSYS MF445dw',
      number: 'PR-0002',
      categoryId: 3,
      status: 'repair',
      purchaseDate: DateTime(2021, 2, 1),
    ),
    testItem(
      uuid: 'old',
      name: 'Acer Aspire A515-54',
      number: 'NB-0001',
      status: 'written_off',
      purchaseDate: DateTime(2017, 9, 1),
      archived: true,
    ),
  ];

  List<InventoryItem> store;
  List<InventoryCategory> categoryList;
  Object? failure;
  final calls = <String>[];
  final queries = <InventoryQuery>[];
  InventoryItemDraft? lastDraft;

  Future<T> _run<T>(String call, T Function() body) async {
    calls.add(call);
    final error = failure;
    if (error != null) throw error;
    return body();
  }

  InventoryItem _replace(String uuid, InventoryItem Function(InventoryItem) f) {
    final index = store.indexWhere((i) => i.uuid == uuid);
    if (index < 0) throw const ServerException('Item not found');
    final next = f(store[index]);
    store = [...store]..[index] = next;
    return next;
  }

  InventoryItem _with(
    InventoryItem i, {
    String? status,
    int? Function()? assignedTo,
    bool? archived,
  }) => InventoryItem(
    id: i.id,
    uuid: i.uuid,
    name: i.name,
    description: i.description,
    categoryId: i.categoryId,
    photoPath: i.photoPath,
    serialNumber: i.serialNumber,
    inventoryNumber: i.inventoryNumber,
    equipmentClass: i.equipmentClass,
    status: status ?? i.status,
    assignedTo: assignedTo == null ? i.assignedTo : assignedTo(),
    purchaseDate: i.purchaseDate,
    createdAt: i.createdAt,
    updatedAt: i.updatedAt,
    archived: archived ?? i.archived,
  );

  InventoryItem _fromDraft(String uuid, InventoryItemDraft d) => InventoryItem(
    id: 100,
    uuid: uuid,
    name: d.name,
    description: d.description,
    categoryId: d.categoryId,
    serialNumber: d.serialNumber,
    inventoryNumber: d.inventoryNumber,
    equipmentClass: d.equipmentClass,
    status: d.status,
    purchaseDate: d.purchaseDate,
    warrantyUntil: d.warrantyUntil,
    photoPath: d.photo == null ? null : 'inventory/${d.photo!.name}',
  );

  List<InventoryItem> _matching(InventoryQuery q) => [
    for (final i in store)
      if ((q.includeArchived || !i.archived) &&
          (q.categoryId == null || i.categoryId == q.categoryId) &&
          (q.status == null || i.status == q.status) &&
          (q.assignedTo == null || i.assignedTo == q.assignedTo))
        i,
  ];

  InventoryItemsPage _page(InventoryQuery q, List<InventoryItem> part) {
    final all = _matching(q);
    return InventoryItemsPage(
      items: part,
      counts: InventoryCounts(
        total: all.length,
        inUse: all.where((i) => i.status == 'in_use').length,
        inStock: all.where((i) => i.status == 'in_stock').length,
        archived: all.where((i) => i.archived).length,
      ),
    );
  }

  @override
  Future<List<InventoryCategory>> categories() =>
      _run('categories', () => categoryList);

  @override
  Future<InventoryCategory> createCategory(String name, String description) =>
      _run('createCategory $name', () {
        final created = InventoryCategory(
          id: 50 + categoryList.length,
          name: name,
          description: description,
        );
        categoryList = [...categoryList, created];
        return created;
      });

  @override
  Future<InventoryCategory> updateCategory(
    int id,
    String name,
    String description,
  ) => _run('updateCategory $id $name', () {
    final next = InventoryCategory(
      id: id,
      name: name,
      description: description,
    );
    categoryList = [for (final c in categoryList) c.id == id ? next : c];
    return next;
  });

  @override
  Future<void> deleteCategory(int id) => _run('deleteCategory $id', () {
    categoryList = [
      for (final c in categoryList)
        if (c.id != id) c,
    ];
  });

  @override
  Future<List<InventoryStatus>> statuses() =>
      _run('statuses', () => inventoryStatusFallback);

  @override
  Future<List<InventoryPerson>> people() => _run(
    'people',
    () => const [
      InventoryPerson(id: 7, name: 'Иван Петров', position: 'Юрист'),
      InventoryPerson(id: 8, name: 'Мария Соколова', position: 'Бухгалтер'),
    ],
  );

  @override
  Future<InventoryItemsPage> items(InventoryQuery query) {
    queries.add(query);
    return _run(
      'items',
      () => _page(
        query,
        _matching(query).skip(query.skip).take(query.limit).toList(),
      ),
    );
  }

  @override
  Future<InventoryItemsPage> allItems(InventoryQuery query) {
    queries.add(query);
    return _run('allItems', () => _page(query, _matching(query)));
  }

  @override
  Future<InventoryItem?> itemByNumber(String number) => _run(
    'itemByNumber $number',
    () => store.where((i) => i.inventoryNumber == number).firstOrNull,
  );

  @override
  Future<InventoryItem> createItem(InventoryItemDraft draft) =>
      _run('createItem', () {
        lastDraft = draft;
        final created = _fromDraft('new', draft);
        store = [created, ...store];
        return created;
      });

  @override
  Future<InventoryItem> updateItem(String uuid, InventoryItemDraft draft) =>
      _run('updateItem $uuid', () {
        lastDraft = draft;
        return _replace(uuid, (_) => _fromDraft(uuid, draft));
      });

  @override
  Future<InventoryItem> assign(String uuid, int userId) => _run(
    'assign $uuid $userId',
    () => _replace(
      uuid,
      (i) => _with(i, status: 'in_use', assignedTo: () => userId),
    ),
  );

  @override
  Future<InventoryItem> unassign(String uuid) => _run(
    'unassign $uuid',
    () => _replace(
      uuid,
      (i) => _with(i, status: 'in_stock', assignedTo: () => null),
    ),
  );

  @override
  Future<InventoryItem> setArchived(String uuid, bool archived) => _run(
    'setArchived $uuid $archived',
    () => _replace(uuid, (i) => _with(i, archived: archived)),
  );

  @override
  Future<void> deleteItem(String uuid) => _run('deleteItem $uuid', () {
    store = [
      for (final i in store)
        if (i.uuid != uuid) i,
    ];
  });

  @override
  Future<Uint8List> photo(String path) => _run('photo $path', () => testPng);
}

class FakeInventoryExporter implements InventoryExporter {
  final calls = <String>[];
  Uint8List? lastPhoto;
  InventorySheetInput? lastSheet;

  @override
  Future<InventoryDocument> card(
    InventoryCardInput input,
    InventoryCardFormat format, {
    Uint8List? photo,
  }) async {
    calls.add('card ${input.item.uuid} ${format.name}');
    lastPhoto = photo;
    return InventoryDocument(
      name: 'card.${format.extension}',
      bytes: Uint8List(1),
    );
  }

  @override
  Future<InventoryDocument> sheet(InventorySheetInput input) async {
    calls.add('sheet ${input.categoryName} ${input.items.length}');
    lastSheet = input;
    return InventoryDocument(name: 'sheet.xlsx', bytes: Uint8List(1));
  }

  @override
  Future<InventoryDocument> qrStickers() async {
    calls.add('qr');
    return InventoryDocument(name: 'qr.pdf', bytes: Uint8List(1));
  }
}

class FakeInventoryFiles extends InventoryFiles {
  FakeInventoryFiles({this.image, this.saves = true});

  InventoryLocalFile? image;
  bool saves;
  final saved = <String>[];
  final printed = <String>[];

  @override
  Future<InventoryLocalFile?> pickImage() async => image;

  @override
  Future<bool> save(InventoryDocument document) async {
    if (saves) saved.add(document.name);
    return saves;
  }

  @override
  Future<void> printDocument(InventoryDocument document) async =>
      printed.add(document.name);
}
