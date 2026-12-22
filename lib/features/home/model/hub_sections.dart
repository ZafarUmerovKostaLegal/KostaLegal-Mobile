import 'package:flutter/material.dart';

import 'hub_tile.dart';

enum HubSectionId { daily, finance, team }

class HubSectionDef {
  const HubSectionDef({
    required this.id,
    required this.tileIds,
    required this.accent,
    required this.accentSoft,
    required this.accentBorder,
  });

  final HubSectionId id;
  final List<String> tileIds;
  final Color accent;
  final Color accentSoft;
  final Color accentBorder;
}

const hubSections = <HubSectionDef>[
  HubSectionDef(
    id: HubSectionId.daily,
    tileIds: [
      'kostaLegalAi',
      'legalHub',
      'timeTracking',
      'kostaDaily',
      'todo',
      'tickets',
      'attendance',
      'callSchedule',
      'fileManager',
    ],
    accent: Color(0xFFB85C5C),
    accentSoft: Color(0xFFF8F3F3),
    accentBorder: Color(0xFFE8D8D8),
  ),
  HubSectionDef(
    id: HubSectionId.finance,
    tileIds: ['expenses', 'accounting', 'hr', 'correspondence', 'admin'],
    accent: Color(0xFF9A8548),
    accentSoft: Color(0xFFF8F6EF),
    accentBorder: Color(0xFFE8E2D0),
  ),
  HubSectionDef(
    id: HubSectionId.team,
    tileIds: [
      'vacationSchedule',
      'inventory',
      'contacts',
      'internalCommunication',
      'rules',
      'help',
      'faq',
      'itSecurity',
    ],
    accent: Color(0xFF5E8575),
    accentSoft: Color(0xFFF0F5F3),
    accentBorder: Color(0xFFD6E4DE),
  ),
];

List<HubNavTile> orderSectionTiles({
  required List<String> defaultIds,
  required Map<String, HubNavTile> byId,
  List<String>? customIds,
}) {
  final visible = defaultIds.where(byId.containsKey).toSet();
  final result = <HubNavTile>[];
  final seen = <String>{};

  if (customIds != null) {
    for (final id in customIds) {
      if (!visible.contains(id) || !seen.add(id)) continue;
      result.add(byId[id]!);
    }
  }

  for (final id in defaultIds) {
    if (!visible.contains(id) || !seen.add(id)) continue;
    result.add(byId[id]!);
  }

  return result;
}

List<({HubSectionDef section, List<HubNavTile> tiles})> buildHubSections(
  List<HubNavTile> visibleTiles, {
  Map<String, List<String>>? customOrders,
}) {
  final byId = {for (final tile in visibleTiles) tile.id: tile};
  return hubSections
      .map((section) {
        final tiles = orderSectionTiles(
          defaultIds: section.tileIds,
          byId: byId,
          customIds: customOrders?[section.id.name],
        );
        return (section: section, tiles: tiles);
      })
      .where((group) => group.tiles.isNotEmpty)
      .toList();
}
