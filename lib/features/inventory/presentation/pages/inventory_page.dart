import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../bloc/inventory_cubit.dart';
import '../inventory_files.dart';
import '../inventory_ui.dart';
import '../widgets/inventory_categories_view.dart';
import '../widgets/inventory_items_view.dart';
import '../widgets/inventory_qr_view.dart';
import 'inventory_scan_page.dart';

enum _Tab {
  items('Позиции', Icons.devices_other_outlined, Icons.devices_other_rounded),
  categories('Категории', Icons.category_outlined, Icons.category_rounded),
  qr('QR-коды', Icons.qr_code_2_outlined, Icons.qr_code_2_rounded);

  const _Tab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class InventoryPage extends StatefulWidget {
  const InventoryPage({
    super.key,
    required this.onOpenTag,
    this.files = const DeviceInventoryFiles(),
    this.scan = openInventoryScanner,
  });

  final Future<void> Function(String code) onOpenTag;
  final InventoryFiles files;
  final InventoryScan scan;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  _Tab _tab = _Tab.items;

  @override
  void initState() {
    super.initState();
    context.inventory.load();
  }

  Future<void> _openTag(String code) async {
    await widget.onOpenTag(code);
    if (mounted) await context.inventory.load();
  }

  Widget _body() => switch (_tab) {
    _Tab.items => InventoryItemsView(files: widget.files, scan: widget.scan),
    _Tab.categories => InventoryCategoriesView(
      onShowItems: (category) {
        context.inventory.setFilters(
          context.inventory.state.filters.withCategory(category.id),
        );
        setState(() => _tab = _Tab.items);
      },
    ),
    _Tab.qr => InventoryQrView(
      files: widget.files,
      onOpenTag: _openTag,
      scan: widget.scan,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final canManage = context.select<InventoryCubit, bool>(
      (cubit) => cubit.state.access.canManageCategories,
    );
    final tabs = [
      for (final tab in _Tab.values)
        if (tab != _Tab.categories || canManage) tab,
    ];
    final index = tabs.indexOf(_tab);
    return AppTabScaffold(
      selectedIndex: index,
      onSelected: (i) => setState(() => _tab = tabs[i]),
      items: [
        for (final tab in tabs)
          FloatingNavItem(
            label: tab.label,
            icon: tab.icon,
            selectedIcon: tab.selectedIcon,
          ),
      ],
      body: _body(),
    );
  }
}
