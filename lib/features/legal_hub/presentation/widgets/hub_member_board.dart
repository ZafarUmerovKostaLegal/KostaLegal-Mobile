import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../domain/hub_member_stats.dart';
import '../../domain/hub_models.dart';
import '../hub_ui.dart';

class HubMemberBoard extends StatelessWidget {
  const HubMemberBoard({super.key, required this.stats});

  final HubMemberStats stats;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HubTiles([
        ('Задач', stats.total, null),
        ('Просрочено', stats.late, hubRed),
        ('На проверке', stats.review, null),
        ('Ожидание', stats.waiting, null),
        ('Срок на неделе', stats.dueWeek, null),
        ('Важные', stats.important, hubAmber),
      ]),
      const SizedBox(height: 8),
      if (stats.total > 0) ...[
        _Bars(
          title: 'По статусам',
          total: stats.total,
          rows: [
            for (final row in stats.byStatus) (row, hubColumnColor(row.id)),
          ],
        ),
        _Bars(
          title: 'По приоритету',
          total: stats.total,
          rows: [
            for (final row in stats.byPriority)
              (row, hubPriorityColors[HubPriority.values.byName(row.id)]!),
          ],
        ),
        _Bars(
          title: 'По проектам',
          total: stats.total,
          rows: [for (final row in stats.byProject) (row, hubBlue)],
        ),
        _Bars(
          title: 'Проверка',
          total: stats.total,
          rows: [
            (
              (
                id: 'reviewer',
                label: 'С проверяющим',
                count: stats.withReviewer,
              ),
              hubBlue,
            ),
            (
              (
                id: 'none',
                label: 'Без проверяющего',
                count: stats.total - stats.withReviewer,
              ),
              hubGray,
            ),
          ],
        ),
        const AppSectionTitle('Сроки'),
      ],
    ],
  );
}

class _Bars extends StatelessWidget {
  const _Bars({required this.title, required this.total, required this.rows});

  final String title;
  final int total;
  final List<(HubSlice, Color)> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return HubPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          for (final (row, color) in rows)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            row.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${row.count}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ExcludeSemantics(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: total == 0 ? 0 : row.count / total,
                          color: color,
                          backgroundColor: scheme.onSurface.withValues(
                            alpha: 0.08,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
