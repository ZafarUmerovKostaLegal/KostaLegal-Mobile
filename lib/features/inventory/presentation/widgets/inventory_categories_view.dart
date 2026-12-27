import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../bloc/inventory_cubit.dart';
import '../bloc/inventory_state.dart';
import '../inventory_ui.dart';
import 'inventory_category_form.dart';

class InventoryCategoriesView extends StatefulWidget {
  const InventoryCategoriesView({super.key, required this.onShowItems});

  final ValueChanged<InventoryCategory> onShowItems;

  @override
  State<InventoryCategoriesView> createState() =>
      _InventoryCategoriesViewState();
}

class _InventoryCategoriesViewState extends State<InventoryCategoriesView> {
  @override
  void initState() {
    super.initState();
    context.inventory.openCategories();
  }

  Future<void> _edit([InventoryCategory? category]) async {
    final saved = await showInventorySheet<bool>(
      context,
      InventoryCategoryForm(category: category),
    );
    if (saved == true && mounted) {
      context.showAppMessage(
        category == null ? 'Категория добавлена' : 'Категория сохранена',
      );
    }
  }

  Future<void> _delete(InventoryCategory category) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: 'Удалить категорию «${category.name}»?',
      message: 'Категорию нельзя будет восстановить.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!confirmed || !mounted) return;
    final error = await context.inventory.deleteCategory(category.id);
    if (mounted) context.showAppMessage(error ?? 'Категория удалена');
  }

  Future<void> _menu(InventoryCategory category) async {
    final action = await showAppActionSheet<VoidCallback>(
      context: context,
      title: category.name,
      caption: 'Категория',
      icon: Icons.folder_outlined,
      actions: [
        AppSheetActionItem(
          value: () => widget.onShowItems(category),
          icon: Icons.devices_other_rounded,
          label: 'Показать технику',
        ),
        AppSheetActionItem(
          value: () => _edit(category),
          icon: Icons.edit_outlined,
          label: 'Изменить',
        ),
        AppSheetActionItem(
          value: () => _delete(category),
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          danger: true,
          separated: true,
        ),
      ],
    );
    if (mounted) action?.call();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<InventoryCubit, InventoryState>(
        builder: (context, state) => ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => Column(
              children: [
                PageGutter(child: _header(state)),
                const SizedBox(height: 10),
                Expanded(child: _list(context, state)),
              ],
            ),
          ),
        ),
      );

  Widget _header(InventoryState state) => Row(
    children: [
      Expanded(
        child: Text(
          state.categories.isEmpty
              ? 'Категории'
              : inventoryCount(
                  state.categories.length,
                  'категория',
                  'категории',
                  'категорий',
                ),
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: context.invScheme.onSurface,
          ),
        ),
      ),
      AppToolButton(
        icon: Icons.add_rounded,
        tooltip: 'Добавить категорию',
        filled: true,
        onPressed: _edit,
      ),
    ],
  );

  Widget _list(BuildContext context, InventoryState state) {
    final gutter = PageInsets.gutterOf(context);
    final error = state.categoriesError;
    return RefreshIndicator.adaptive(
      onRefresh: context.inventory.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          gutter,
          2,
          gutter,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (error != null)
            AppErrorBanner(error, onRetry: context.inventory.load)
          else if (state.categories.isEmpty)
            state.loadingCategories
                ? const Padding(
                    padding: EdgeInsets.only(top: 72),
                    child: Center(child: AppSpinner()),
                  )
                : AppEmptyState(
                    icon: Icons.category_outlined,
                    title: 'Нет категорий',
                    text: 'Категории помогают разложить технику по видам.',
                    action: FilledButton(
                      style: appButtonStyle,
                      onPressed: _edit,
                      child: const Text('Добавить категорию'),
                    ),
                  ),
          for (final category in state.categories)
            Padding(
              key: ValueKey(category.id),
              padding: const EdgeInsets.only(bottom: 8),
              child: _CategoryTile(
                category: category,
                count: state.categoryCounts[category.id] ?? 0,
                selected: state.filters.categoryId == category.id,
                onTap: () => widget.onShowItems(category),
                onMenu: () => _menu(category),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.count,
    required this.selected,
    required this.onTap,
    required this.onMenu,
  });

  final InventoryCategory category;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    final description = category.description.trim();
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
          child: Row(
            children: [
              const AppSheetIconTile(icon: Icons.folder_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 8),
                AppTag(label: '$count', color: scheme.primary),
              ],
              IconButton(
                onPressed: onMenu,
                tooltip: 'Действия с категорией',
                icon: AppIcon(
                  Icons.more_vert_rounded,
                  size: 21,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
