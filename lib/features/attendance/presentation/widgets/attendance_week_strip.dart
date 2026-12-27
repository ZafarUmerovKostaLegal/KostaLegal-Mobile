import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../domain/utils/attendance_logic.dart';

class AttendanceWeekStrip extends StatelessWidget {
  const AttendanceWeekStrip({
    super.key,
    required this.anchor,
    required this.selected,
    required this.today,
    required this.onDay,
    required this.onShift,
  });

  final String anchor;
  final String? selected;
  final String today;
  final ValueChanged<String> onDay;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final days = weekDays(anchor);
    final canForward = days.last.compareTo(today) < 0;
    return Row(
      children: [
        IconButton(
          tooltip: 'Предыдущая неделя',
          visualDensity: VisualDensity.compact,
          onPressed: () => onShift(-1),
          icon: const AppIcon(Icons.chevron_left_rounded),
        ),
        for (final day in days)
          Expanded(
            child: _DayCell(
              day: day,
              selected: day == selected,
              isToday: day == today,
              enabled: day.compareTo(today) <= 0,
              onTap: () => onDay(day),
            ),
          ),
        IconButton(
          tooltip: 'Следующая неделя',
          visualDensity: VisualDensity.compact,
          onPressed: canForward ? () => onShift(1) : null,
          icon: const AppIcon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.enabled,
    required this.onTap,
  });

  final String day;
  final bool selected;
  final bool isToday;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weekend = isWeekendYmd(day);
    final fg = selected
        ? scheme.onPrimary
        : !enabled
        ? scheme.onSurface.withValues(alpha: 0.3)
        : weekend
        ? scheme.onSurfaceVariant
        : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected ? scheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: enabled && !selected ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  weekdayShort(day),
                  style: TextStyle(
                    fontSize: 11,
                    color: fg.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${parseYmd(day).day}',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isToday
                        ? (selected ? scheme.onPrimary : scheme.primary)
                        : Colors.transparent,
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
