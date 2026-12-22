import 'package:flutter/material.dart';

import '../../../core/auth/account_access.dart';
import '../../../core/router/app_routes.dart';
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

const kostaLegalAiTile = HubNavTile(
  id: 'kostaLegalAi',
  path: AppRoutes.kostaLegalAi,
  label: 'Kosta Legal AI',
  icon: Icons.auto_awesome_outlined,
);

List<HubNavTile> buildHubTiles(User? user, {bool loading = false}) {
  final fromNav = getVisibleAppNavItems(user, loading: loading)
      .where((item) => item.id != AppNavId.home)
      .map(
        (item) => HubNavTile(
          id: item.id.name,
          path: item.path,
          label: item.label,
          icon: item.icon,
        ),
      );

  return [if (!isRestrictedAccount(user?.email)) kostaLegalAiTile, ...fromNav];
}
