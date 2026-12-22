import 'hub_sections.dart';
import 'hub_tile.dart';

String normalizeHubSearch(String value) =>
    value.trim().toLowerCase().replaceAll('ё', 'е');

List<HubNavTile> filterHubTiles(
  List<HubNavTile> tiles, {
  String query = '',
  HubSectionId? section,
}) {
  final needle = normalizeHubSearch(query);
  final sectionIds = section == null
      ? null
      : hubSections.firstWhere((item) => item.id == section).tileIds.toSet();
  return [
    for (final tile in tiles)
      if ((sectionIds == null || sectionIds.contains(tile.id)) &&
          normalizeHubSearch(tile.label).contains(needle))
        tile,
  ];
}
