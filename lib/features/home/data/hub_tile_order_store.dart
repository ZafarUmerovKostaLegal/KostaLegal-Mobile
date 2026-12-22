import 'package:shared_preferences/shared_preferences.dart';

import '../domain/hub_tile_order_repository.dart';

class HubTileOrderStore implements HubTileOrderRepository {
  HubTileOrderStore(this._prefs);

  static const _prefix = 'hub_tile_order_';

  final SharedPreferences _prefs;

  @override
  List<String>? load(String sectionId) {
    final stored = _prefs.getStringList('$_prefix$sectionId');
    if (stored == null || stored.isEmpty) return null;
    return List<String>.unmodifiable(stored);
  }

  @override
  Future<void> save(String sectionId, List<String> tileIds) async {
    await _prefs.setStringList('$_prefix$sectionId', tileIds);
  }
}
