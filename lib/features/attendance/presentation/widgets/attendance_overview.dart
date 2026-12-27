import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../domain/entities/attendance_status.dart';
import '../attendance_ui.dart';

class AttendanceStatsCard extends StatelessWidget {
  const AttendanceStatsCard({
    super.key,
    required this.counts,
    required this.selected,
    required this.onSelect,
    required this.footer,
    required this.isPeriod,
    this.loading = false,
  });

  final Map<AttendanceStatus, int> counts;
  final AttendanceStatus? selected;
  final ValueChanged<AttendanceStatus?> onSelect;

  final String footer;
  final bool isPeriod;
  final bool loading;

  static const _order = [
    AttendanceStatus.presentOnTime,
    AttendanceStatus.late,
    AttendanceStatus.absent,
  ];

  String _label(AttendanceStatus s) => switch (s) {
    AttendanceStatus.presentOnTime => 'Вовремя',
    AttendanceStatus.late => isPeriod ? 'Опозданий' : 'Опоздали',
    AttendanceStatus.absent => isPeriod ? 'Пропусков' : 'Не пришли',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = counts.values.fold(0, (a, b) => a + b);

    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final s in _order)
                Expanded(
                  child: _StatCell(
                    label: _label(s),
                    value: loading ? '…' : '${counts[s] ?? 0}',
                    color: s.color,
                    selected: selected == s,
                    onTap: () => onSelect(selected == s ? null : s),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 6,
                child: loading || total == 0
                    ? ColoredBox(
                        color: scheme.surfaceContainerHighest,
                        child: const SizedBox.expand(),
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final s in _order)
                            if ((counts[s] ?? 0) > 0)
                              Expanded(
                                flex: counts[s]!,
                                child: ColoredBox(color: s.color),
                              ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              loading ? 'Загрузка…' : footer,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.label,
    required this.value,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: selected ? softOf(context, color) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? color : Colors.transparent),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Column(
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (selected) ...[
                      AppIcon(Icons.filter_alt_rounded, size: 13, color: color),
                      const SizedBox(width: 2),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.w600 : null,
                          color: selected ? color : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
