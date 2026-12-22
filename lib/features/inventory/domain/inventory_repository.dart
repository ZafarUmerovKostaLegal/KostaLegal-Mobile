import 'dart:typed_data';

import 'inventory_card.dart';
import 'inventory_models.dart';

abstract class InventoryRepository {
  Future<List<InventoryCategory>> categories();
  Future<InventoryCategory> createCategory(String name, String description);
  Future<InventoryCategory> updateCategory(
    int id,
    String name,
    String description,
  );
  Future<void> deleteCategory(int id);

  Future<List<InventoryStatus>> statuses();
  Future<List<InventoryPerson>> people();

  Future<InventoryItemsPage> items(InventoryQuery query);
  Future<InventoryItemsPage> allItems(InventoryQuery query);
  Future<InventoryItem?> itemByNumber(String number);
  Future<InventoryItem> createItem(InventoryItemDraft draft);
  Future<InventoryItem> updateItem(String uuid, InventoryItemDraft draft);
  Future<InventoryItem> assign(String uuid, int userId);
  Future<InventoryItem> unassign(String uuid);
  Future<InventoryItem> setArchived(String uuid, bool archived);
  Future<void> deleteItem(String uuid);
  Future<Uint8List> photo(String path);
}

abstract class InventoryExporter {
  Future<InventoryDocument> card(
    InventoryCardInput input,
    InventoryCardFormat format, {
    Uint8List? photo,
  });
  Future<InventoryDocument> sheet(InventorySheetInput input);
  Future<InventoryDocument> qrStickers();
}
