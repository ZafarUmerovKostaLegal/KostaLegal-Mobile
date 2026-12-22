import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../bloc/inventory_cubit.dart';
import '../bloc/inventory_state.dart';
import '../inventory_files.dart';
import '../inventory_ui.dart';
import '../pages/inventory_scan_page.dart';
import 'inventory_category_picker.dart';
import 'inventory_filters_sheet.dart';
import 'inventory_item_form.dart';
import 'inventory_item_sheet.dart';
import 'inventory_item_tile.dart';
import 'inventory_kpi.dart';

class InventoryItemsView extends StatefulWidget {
  const InventoryItemsView({
    super.key,
    required this.files,
    this.scan = openInventoryScanner,
  });

  final InventoryFiles files;
  final InventoryScan scan;

  @override
  State<InventoryItemsView> createState() => _InventoryItemsViewState();
}

class _InventoryItemsViewState extends State<InventoryItemsView> {
  bool _exporting = false;

  Future<void> _pickCategory(InventoryState state) async {
    final id = await pickInventoryCategory(
      context,
      categories: state.categories,
      selectedId: state.filters.categoryId,
      withAll: true,
    );
    if (id == null || !mounted) return;
    await _setCategory(id == inventoryAllCategories ? null : id);
  }

  Future<void> _setCategory(int? id) => context.inventory.setFilters(
    context.inventory.state.filters.withCategory(id),
  );

  Future<void> _openFilters() async {
    final filters = await showInventorySheet<InventoryFilters>(
      context,
      const InventoryFiltersSheet(),
    );
    if (filters != null && mounted) {
      await context.inventory.setFilters(filters);
    }
  }

  Future<void> _export() async {
    if (context.inventory.state.filters.categoryId == null) {
      context.showAppMessage('Сначала выберите категорию в фильтре');
      return;
    }
    setState(() => _exporting = true);
    final result = await context.inventory.exportCategory();
    final document = result.value;
    var message = result.error;
    if (document != null) {
      try {
        if (await widget.files.save(document)) message = 'Таблица сохранена';
      } catch (_) {
        message = 'Не удалось выгрузить Excel';
      }
    }
    if (!mounted) return;
    setState(() => _exporting = false);
    if (message != null) context.showAppMessage(message);
  }

  Future<void> _create() async {
    final saved = await showInventorySheet<InventoryItem>(
      context,
      InventoryItemForm(files: widget.files, scan: widget.scan),
      expand: true,
      enableDrag: false,
    );
    if (saved != null && mounted) {
      context.showAppMessage('Позиция «${saved.name}» добавлена');
    }
  }

  Future<void> _open(InventoryItem item) async {
    final deleted = await showInventorySheet<bool>(
      context,
      InventoryItemSheet(item: item, files: widget.files, scan: widget.scan),
    );
    if (deleted == true && mounted) {
      context.showAppMessage('Позиция удалена');
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.extentAfter < 500) context.inventory.loadMore();
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<InventoryCubit, InventoryState>(
        builder: (context, state) => ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => Column(
              children: [
                PageGutter(child: _toolbar(state)),
                SizedBox(
                  height: 10,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: state.loadingItems && state.items.isNotEmpty
                        ? const LinearProgressIndicator(minHeight: 2)
                        : null,
                  ),
                ),
                Expanded(child: _list(context, state)),
              ],
            ),
          ),
        ),
      );

  Widget _toolbar(InventoryState state) => Row(
    children: [
      Expanded(
        child: AppPickerField(
          height: 44,
          leading: Icons.category_outlined,
          value: state.category(state.filters.categoryId)?.name,
          placeholder: 'Все категории',
          onTap: () => _pickCategory(state),
          onClear: () => _setCategory(null),
        ),
      ),
      const SizedBox(width: 8),
      AppToolButton(
        icon: Icons.tune_rounded,
        tooltip: 'Фильтры',
        badge: state.filters.extraCount,
        onPressed: _openFilters,
      ),
      const SizedBox(width: 8),
      AppToolButton(
        icon: Icons.table_view_outlined,
        tooltip: 'Выгрузить в Excel',
        busy: _exporting,
        muted: state.filters.categoryId == null,
        onPressed: _export,
      ),
      if (state.access.canEdit) ...[
        const SizedBox(width: 8),
        AppToolButton(
          icon: Icons.add_rounded,
          tooltip: 'Добавить позицию',
          filled: true,
          onPressed: _create,
        ),
      ],
    ],
  );

  Widget _list(BuildContext context, InventoryState state) {
    final gutter = PageInsets.gutterOf(context);
    final bottom = 24 + MediaQuery.paddingOf(context).bottom;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: RefreshIndicator(
        onRefresh: context.inventory.load,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth - gutter * 2 >= 620 ? 2 : 1;
            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 8),
                  sliver: SliverList.list(
                    children: [
                      if (state.itemsError != null)
                        AppErrorBanner(
                          state.itemsError!,
                          onRetry: context.inventory.load,
                        ),
                      InventoryKpi(
                        counts: state.counts,
                        loading: state.loadingItems && state.items.isEmpty,
                      ),
                    ],
                  ),
                ),
                if (state.items.isEmpty)
                  SliverToBoxAdapter(child: _placeholder(state))
                else
                  SliverPadding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    sliver: SliverList.separated(
                      itemCount: (state.items.length / columns).ceil(),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, row) => columns == 1
                          ? _tile(state, row)
                          : _pair(state, row * 2),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: state.loadingMore
                      ? const Padding(
                          padding: EdgeInsets.only(top: 14),
                          child: Center(
                            child: SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                              ),
                            ),
                          ),
                        )
                      : null,
                ),
                SliverToBoxAdapter(child: SizedBox(height: bottom)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _tile(InventoryState state, int index) {
    final item = state.items[index];
    return InventoryItemTile(
      key: ValueKey(item.uuid),
      item: item,
      state: state,
      onTap: () => _open(item),
    );
  }

  Widget _pair(InventoryState state, int first) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: _tile(state, first)),
      const SizedBox(width: 8),
      Expanded(
        child: first + 1 < state.items.length
            ? _tile(state, first + 1)
            : const SizedBox.shrink(),
      ),
    ],
  );

  Widget _placeholder(InventoryState state) {
    if (state.loadingItems) {
      return const Padding(
        padding: EdgeInsets.only(top: 72),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.itemsError != null) return const SizedBox.shrink();
    if (!state.filters.isEmpty) {
      return AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'Нет позиций',
        text: 'Под выбранные фильтры ничего не подошло.',
        action: OutlinedButton(
          style: appButtonStyle,
          onPressed: () =>
              context.inventory.setFilters(const InventoryFilters()),
          child: const Text('Сбросить фильтры'),
        ),
      );
    }
    return AppEmptyState(
      icon: Icons.devices_other_rounded,
      title: 'Нет позиций',
      text: 'Здесь появится техника офиса.',
      action: state.access.canEdit
          ? FilledButton(
              style: appButtonStyle,
              onPressed: _create,
              child: const Text('Добавить первую'),
            )
          : null,
    );
  }
}
