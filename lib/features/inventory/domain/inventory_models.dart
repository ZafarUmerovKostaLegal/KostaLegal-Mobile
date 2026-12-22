import 'dart:typed_data';

import 'package:equatable/equatable.dart';

const inventoryStatusFallback = [
  InventoryStatus(value: 'in_use', label: 'В использовании'),
  InventoryStatus(value: 'in_stock', label: 'На складе'),
  InventoryStatus(value: 'repair', label: 'В ремонте'),
  InventoryStatus(value: 'written_off', label: 'Списано'),
];

class InventoryStatus extends Equatable {
  const InventoryStatus({required this.value, required this.label});

  final String value;
  final String label;

  @override
  List<Object?> get props => [value, label];
}

class InventoryCategory extends Equatable {
  const InventoryCategory({
    required this.id,
    required this.name,
    this.description = '',
    this.sortOrder = 0,
  });

  final int id;
  final String name;
  final String description;
  final int sortOrder;

  @override
  List<Object?> get props => [id, name, description, sortOrder];
}

class InventoryPerson extends Equatable {
  const InventoryPerson({
    required this.id,
    this.name = '',
    this.email = '',
    this.position = '',
    this.unavailable = false,
  });

  final int id;
  final String name;
  final String email;
  final String position;
  final bool unavailable;

  String get label {
    if (name.trim().isNotEmpty) return name.trim();
    if (email.trim().isNotEmpty) return email.trim();
    return 'Сотрудник №$id';
  }

  @override
  List<Object?> get props => [id, name, email, position, unavailable];
}

class InventoryItem extends Equatable {
  const InventoryItem({
    required this.id,
    required this.uuid,
    required this.name,
    required this.categoryId,
    required this.inventoryNumber,
    required this.status,
    this.description = '',
    this.photoPath,
    this.serialNumber = '',
    this.equipmentClass,
    this.assignedTo,
    this.assignedAt,
    this.purchaseDate,
    this.warrantyUntil,
    this.createdAt,
    this.updatedAt,
    this.archived = false,
  });

  final int id;
  final String uuid;
  final String name;
  final String description;
  final int categoryId;
  final String? photoPath;
  final String serialNumber;
  final String inventoryNumber;
  final String? equipmentClass;
  final String status;
  final int? assignedTo;
  final DateTime? assignedAt;
  final DateTime? purchaseDate;
  final DateTime? warrantyUntil;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool archived;

  @override
  List<Object?> get props => [
    id,
    uuid,
    name,
    description,
    categoryId,
    photoPath,
    serialNumber,
    inventoryNumber,
    equipmentClass,
    status,
    assignedTo,
    assignedAt,
    purchaseDate,
    warrantyUntil,
    createdAt,
    updatedAt,
    archived,
  ];
}

class InventoryCounts extends Equatable {
  const InventoryCounts({
    this.total = 0,
    this.inUse = 0,
    this.inStock = 0,
    this.archived = 0,
  });

  final int total;
  final int inUse;
  final int inStock;
  final int archived;

  @override
  List<Object?> get props => [total, inUse, inStock, archived];
}

class InventoryItemsPage extends Equatable {
  const InventoryItemsPage({required this.items, required this.counts});

  final List<InventoryItem> items;
  final InventoryCounts counts;

  @override
  List<Object?> get props => [items, counts];
}

class InventoryQuery extends Equatable {
  const InventoryQuery({
    this.skip = 0,
    this.limit = 24,
    this.categoryId,
    this.status,
    this.assignedTo,
    this.includeArchived = false,
  });

  final int skip;
  final int limit;
  final int? categoryId;
  final String? status;
  final int? assignedTo;
  final bool includeArchived;

  InventoryQuery at(int skip, int limit) => InventoryQuery(
    skip: skip,
    limit: limit,
    categoryId: categoryId,
    status: status,
    assignedTo: assignedTo,
    includeArchived: includeArchived,
  );

  @override
  List<Object?> get props => [
    skip,
    limit,
    categoryId,
    status,
    assignedTo,
    includeArchived,
  ];
}

class InventoryLocalFile extends Equatable {
  const InventoryLocalFile({
    required this.path,
    required this.name,
    this.size = 0,
  });

  final String path;
  final String name;
  final int size;

  @override
  List<Object?> get props => [path, name, size];
}

class InventoryItemDraft extends Equatable {
  const InventoryItemDraft({
    required this.name,
    required this.categoryId,
    required this.inventoryNumber,
    this.description = '',
    this.serialNumber = '',
    this.equipmentClass,
    this.status = 'in_stock',
    this.purchaseDate,
    this.warrantyUntil,
    this.photo,
  });

  final String name;
  final int categoryId;
  final String inventoryNumber;
  final String description;
  final String serialNumber;
  final String? equipmentClass;
  final String status;
  final DateTime? purchaseDate;
  final DateTime? warrantyUntil;
  final InventoryLocalFile? photo;

  @override
  List<Object?> get props => [
    name,
    categoryId,
    inventoryNumber,
    description,
    serialNumber,
    equipmentClass,
    status,
    purchaseDate,
    warrantyUntil,
    photo,
  ];
}

class InventoryDocument {
  const InventoryDocument({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}
