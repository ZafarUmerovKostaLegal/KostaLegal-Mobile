import 'package:flutter/material.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../model/hub_create_action.dart';
import '../../model/hub_sections.dart';
import '../../model/hub_tile.dart';

typedef HubFilterChoice = ({HubSectionId? section});

IconData _sectionIcon(HubSectionId id) => switch (id) {
  HubSectionId.daily => Icons.today_outlined,
  HubSectionId.finance => Icons.account_balance_wallet_outlined,
  HubSectionId.team => Icons.groups_outlined,
};

IconData _createIcon(HubCreateAction action) => switch (action) {
  HubCreateAction.timeEntry => Icons.timer_outlined,
  HubCreateAction.expense => Icons.receipt_long_outlined,
  HubCreateAction.ticket => Icons.confirmation_number_outlined,
  HubCreateAction.vacation => Icons.beach_access_outlined,
};

Future<HubFilterChoice?> showHubFilterSheet({
  required BuildContext context,
  required List<HubNavTile> tiles,
  required HubSectionId? selected,
}) {
  final strings = AppStrings.of(context);
  final groups = buildHubSections(tiles);
  final total = groups.fold<int>(0, (sum, group) => sum + group.tiles.length);
  return showAppActionSheet<HubFilterChoice>(
    context: context,
    icon: Icons.filter_list_rounded,
    caption: strings.hubFilterCaption,
    title: strings.hubFilter,
    actions: [
      AppSheetActionItem(
        value: (section: null),
        icon: Icons.grid_view_rounded,
        label: strings.hubFilterAll,
        hint: strings.hubSectionCount(total),
        selected: selected == null,
      ),
      for (final group in groups)
        AppSheetActionItem(
          value: (section: group.section.id),
          icon: _sectionIcon(group.section.id),
          label: strings.sectionTitle(group.section.id.name),
          hint: strings.hubSectionCount(group.tiles.length),
          selected: selected == group.section.id,
        ),
    ],
  );
}

Future<HubCreateAction?> showHubCreateSheet({
  required BuildContext context,
  required List<HubCreateAction> actions,
}) {
  final strings = AppStrings.of(context);
  return showAppActionSheet<HubCreateAction>(
    context: context,
    icon: Icons.add_rounded,
    caption: strings.hubCreateCaption,
    title: strings.hubCreateTitle,
    actions: [
      for (final action in actions)
        AppSheetActionItem(
          value: action,
          icon: _createIcon(action),
          label: strings.hubCreateLabel(action.name),
          hint: strings.hubCreateHint(action.name),
        ),
    ],
  );
}
