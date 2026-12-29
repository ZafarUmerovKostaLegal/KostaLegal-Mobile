import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';

class TtListTileCard extends StatelessWidget {
  const TtListTileCard({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.3,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<T?> showTtPicker<T>({
  required BuildContext context,
  required String title,
  required IconData icon,
  required List<T> items,
  required String Function(T) labelOf,
  T? selected,
}) => showAppSearchSheet<T>(
  context: context,
  title: title,
  icon: icon,
  searchHint: 'Поиск',
  emptyText: 'Ничего не найдено',
  search: (query) => [
    for (final item in items)
      if (labelOf(item).toLowerCase().contains(query.trim().toLowerCase()))
        item,
  ],
  itemBuilder: (_, item, onTap) => AppSheetAction(
    icon: icon,
    label: labelOf(item),
    selected: item == selected,
    trailing: item == selected ? null : const SizedBox.shrink(),
    onTap: onTap,
  ),
);

void ttSnack(BuildContext context, String message) =>
    context.showAppMessage(message);
