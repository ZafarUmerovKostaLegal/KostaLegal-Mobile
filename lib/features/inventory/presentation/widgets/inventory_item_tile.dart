import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../domain/equipment_score.dart';
import '../../domain/inventory_models.dart';
import '../../domain/laptop_ram.dart';
import '../bloc/inventory_state.dart';
import '../inventory_ui.dart';

class InventoryItemTile extends StatelessWidget {
  const InventoryItemTile({
    super.key,
    required this.item,
    required this.state,
    required this.onTap,
  });

  final InventoryItem item;
  final InventoryState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.invScheme;
    final category = state.category(item.categoryId)?.name;
    final score = item.score();
    final assigned = item.assignedTo != null;
    final hasRamSlot = laptopRamHint(item, category) != null;
    return Opacity(
      opacity: item.archived ? 0.6 : 1,
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InventoryThumb(item: item),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          if (score != null) ...[
                            const SizedBox(width: 8),
                            InventoryScoreTag(score: score),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      _Line(
                        [
                          ?category,
                          item.inventoryNumber,
                        ].where((v) => v.isNotEmpty).join(' · '),
                        color: scheme.onSurfaceVariant,
                      ),
                      if (assigned || item.status == 'in_use') ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            AppIcon(
                              assigned
                                  ? Icons.person_rounded
                                  : Icons.person_off_outlined,
                              size: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: _Line(
                                assigned
                                    ? state.person(item.assignedTo)?.label ??
                                          'Закреплено'
                                    : 'Не закреплено',
                                color: scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          inventoryStatusTag(
                            item.status,
                            state.statusLabel(item.status),
                          ),
                          if (hasRamSlot)
                            const AppTag(
                              label: 'Слот ОЗУ',
                              color: inventoryRamColor,
                            ),
                          if (item.archived)
                            const AppTag(
                              label: 'В архиве',
                              color: inventoryMutedColor,
                            ),
                          if (item.description.trim().isNotEmpty)
                            Tooltip(
                              message: 'Есть заметки',
                              child: AppIcon(
                                Icons.sticky_note_2_outlined,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: 12.5,
      height: 1.3,
      fontWeight: FontWeight.w500,
      color: color,
    ),
  );
}
