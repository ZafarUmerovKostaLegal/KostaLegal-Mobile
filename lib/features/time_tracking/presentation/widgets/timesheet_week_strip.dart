import 'package:flutter/material.dart';

import '../../domain/timesheet_dates.dart';
import 'timesheet_layout_density.dart';
import '../tt_palette.dart';

class TimesheetWeekStrip extends StatelessWidget {
  const TimesheetWeekStrip({
    super.key,
    required this.anchorDate,
    required this.hoursByDate,
    required this.onDateSelected,
    required this.isClosed,
  });

  final DateTime anchorDate;
  final Map<String, int> hoursByDate;
  final ValueChanged<DateTime> onDateSelected;
  final bool Function(String ymd) isClosed;

  @override
  Widget build(BuildContext context) {
    final weekStart = TimesheetDates.startOfWeek(anchorDate);
    final scheme = Theme.of(context).colorScheme;
    final selectedYmd = TimesheetDates.ymd(anchorDate);
    final todayYmd = TimesheetDates.ymd(DateTime.now());
    final density = TimesheetLayoutDensity.of(context);
    final compact = density != TimesheetDensity.comfortable;
    final vPad = compact ? 4.0 : 5.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 6 : 8,
        0,
        compact ? 6 : 8,
        compact ? 4 : 6,
      ),
      child: Row(
        children: List.generate(7, (index) {
          final day = TimesheetDates.addDays(weekStart, index);
          final ymd = TimesheetDates.ymd(day);
          final selected = ymd == selectedYmd;
          final isToday = ymd == todayYmd;
          final seconds = hoursByDate[ymd] ?? 0;
          final closed = isClosed(ymd);
          final future = day.isAfter(TimesheetDates.dateOnly(DateTime.now()));

          return Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 2),
              child: Material(
                key: ValueKey('week-day-$ymd'),
                color: closed
                    ? scheme.ttClosedSoft
                    : selected
                    ? scheme.primary.withValues(alpha: 0.10)
                    : scheme.surface,
                borderRadius: BorderRadius.circular(compact ? 10 : 12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(compact ? 10 : 12),
                  onTap: future && seconds == 0
                      ? null
                      : () => onDateSelected(day),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: vPad),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(compact ? 10 : 12),
                      border: Border.all(
                        color: selected
                            ? scheme.primary
                            : (isToday
                                  ? scheme.primary.withValues(alpha: 0.35)
                                  : closed
                                  ? scheme.ttClosedBorder
                                  : scheme.ttBorder),
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          TimesheetDates.weekdaysShort[index],
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: closed
                                    ? scheme.ttOnClosedSoft
                                    : scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                                fontSize: 9,
                                height: 1,
                              ),
                        ),
                        SizedBox(height: compact ? 2 : 3),
                        Text(
                          '${day.day}',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: compact ? 12 : 14,
                                height: 1.1,
                                color: future && !selected
                                    ? scheme.ttTextSoft
                                    : scheme.onSurface,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          seconds > 0
                              ? TimesheetDates.formatClock(seconds)
                              : '—',
                          style: TextStyle(
                            fontSize: 9,
                            height: 1.1,
                            fontWeight: FontWeight.w600,
                            color: seconds > 0
                                ? (selected
                                      ? scheme.primary
                                      : scheme.ttTextMedium)
                                : closed
                                ? scheme.ttOnClosedSoft
                                : scheme.ttTextFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
