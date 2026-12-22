import 'package:flutter/material.dart';

import '../../domain/inventory_models.dart';
import '../inventory_ui.dart';

class InventoryKpi extends StatelessWidget {
  const InventoryKpi({super.key, required this.counts, required this.loading});

  final InventoryCounts counts;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    final cells = [
      ('Всего', counts.total, scheme.onSurface, 'Позиций в выборке'),
      (
        'Выдано',
        counts.inUse,
        context.readableInk(inventoryStatusColor('in_use')),
        'В использовании у сотрудников',
      ),
      (
        'На складе',
        counts.inStock,
        context.readableInk(inventoryStatusColor('in_stock')),
        'Готово к выдаче',
      ),
      (
        'Архив',
        counts.archived,
        context.readableInk(inventoryMutedColor),
        'Списано или не активно',
      ),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (index, (label, value, color, hint))
                in cells.indexed) ...[
              if (index > 0)
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: scheme.outlineVariant,
                ),
              Expanded(
                child: Tooltip(
                  message: hint,
                  child: Column(
                    children: [
                      Text(
                        loading ? '…' : '$value',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 1),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
