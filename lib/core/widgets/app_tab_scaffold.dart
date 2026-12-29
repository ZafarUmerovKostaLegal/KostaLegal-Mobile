import 'package:flutter/material.dart';

import 'app_icon.dart';
import 'app_toolbar_scaffold.dart';
import 'floating_nav_bar.dart';

class AppTabScaffold extends StatelessWidget {
  const AppTabScaffold({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.body,
    this.toolbar,
  });

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget body;
  final AppToolbarRow? toolbar;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final tabbed = items.length > 1;
    if (toolbar case final toolbar? when !tabbed) {
      return AppToolbarScaffold(toolbar: toolbar, body: body);
    }
    final useRail = tabbed && (size.width >= 600 || size.width > size.height);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final content = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: body,
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      extendBody: tabbed && !useRail,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: useRail
          ? Row(
              children: [
                _Rail(
                  items: items,
                  selectedIndex: selectedIndex,
                  onSelected: onSelected,
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                Expanded(child: content),
              ],
            )
          : content,
      bottomNavigationBar: !tabbed || useRail || keyboard > 0
          ? null
          : FloatingNavBar(
              selectedIndex: selectedIndex,
              onSelected: onSelected,
              items: items,
            ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  Widget _icon(FloatingNavItem item, IconData icon, double size, Color color) =>
      Badge(
        isLabelVisible: item.badgeCount > 0,
        label: Text('${item.badgeCount}'),
        backgroundColor: const Color(0xFFE6282C),
        child: AppIcon(icon, size: size, color: color),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    TextStyle label(Color color, FontWeight weight) => Theme.of(context)
        .textTheme
        .labelSmall!
        .copyWith(fontSize: 11, fontWeight: weight, color: color);
    return Material(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        right: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: NavigationRail(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onSelected,
                  backgroundColor: scheme.surface,
                  labelType: NavigationRailLabelType.all,
                  minWidth: 86,
                  groupAlignment: 0,
                  indicatorColor: scheme.primary.withValues(alpha: 0.12),
                  selectedLabelTextStyle: label(
                    scheme.primary,
                    FontWeight.w600,
                  ),
                  unselectedLabelTextStyle: label(
                    scheme.onSurfaceVariant,
                    FontWeight.w500,
                  ),
                  destinations: [
                    for (final item in items)
                      NavigationRailDestination(
                        icon: _icon(
                          item,
                          item.icon,
                          22,
                          scheme.onSurfaceVariant,
                        ),
                        selectedIcon: _icon(
                          item,
                          item.selectedIcon,
                          24,
                          scheme.primary,
                        ),
                        label: Text(item.label),
                        padding: const EdgeInsets.symmetric(vertical: 2),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
