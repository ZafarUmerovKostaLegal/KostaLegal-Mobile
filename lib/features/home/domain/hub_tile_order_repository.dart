abstract interface class HubTileOrderRepository {
  List<String>? load(String sectionId);

  Future<void> save(String sectionId, List<String> tileIds);
}
