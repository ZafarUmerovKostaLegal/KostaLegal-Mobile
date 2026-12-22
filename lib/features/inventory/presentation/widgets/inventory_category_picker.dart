import 'package:flutter/material.dart';

import '../../../../core/widgets/app_sheet.dart';
import '../../domain/inventory_models.dart';

const inventoryAllCategories = 0;

Future<int?> pickInventoryCategory(
  BuildContext context, {
  required List<InventoryCategory> categories,
  required int? selectedId,
  bool withAll = false,
}) => showAppActionSheet<int>(
  context: context,
  title: 'Категория',
  caption: withAll ? 'Фильтр' : 'Выберите',
  icon: Icons.category_outlined,
  actions: [
    if (withAll)
      AppSheetActionItem(
        value: inventoryAllCategories,
        icon: Icons.apps_rounded,
        label: 'Все категории',
        selected: selectedId == null,
      ),
    for (final category in categories)
      AppSheetActionItem(
        value: category.id,
        icon: Icons.folder_outlined,
        label: category.name,
        selected: category.id == selectedId,
      ),
  ],
);
