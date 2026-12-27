import 'package:flutter/material.dart';

import '../../../core/shell/app_nav_config.dart';
import '../../auth/domain/entities/user.dart';

class HubNavTile {
  const HubNavTile({
    required this.id,
    required this.path,
    required this.label,
    required this.icon,
  });

  final String id;
  final String path;
  final String label;
  final IconData icon;
}

List<HubNavTile> buildHubTiles(User? user, {bool loading = false}) {
  return getVisibleAppNavItems(user, loading: loading)
      .where((item) => item.id != AppNavId.home)
      .map(
        (item) => HubNavTile(
          id: item.id.name,
          path: item.path,
          label: item.label,
          icon: item.icon,
        ),
      )
      .toList();
}
