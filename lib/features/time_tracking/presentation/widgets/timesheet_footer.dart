import 'package:flutter/material.dart';

import '../../domain/timesheet_dates.dart';
import '../tt_palette.dart';

class TimesheetFooter extends StatelessWidget {
  const TimesheetFooter({
    super.key,
    required this.dayTotalSeconds,
    required this.weekTotalSeconds,
  });

  final int dayTotalSeconds;
  final int weekTotalSeconds;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.ttBorder),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _SummaryCell(
                label: 'День',
                value: TimesheetDates.formatClock(dayTotalSeconds),
              ),
            ),
            VerticalDivider(
              width: 16,
              thickness: 1,
              color: scheme.outlineVariant,
            ),
            Expanded(
              flex: 2,
              child: _SummaryCell(
                label: 'Неделя',
                value:
                    '${TimesheetDates.formatClock(weekTotalSeconds)} / '
                    '${TimesheetDates.formatClock(kWeeklyNormSeconds)}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            maxLines: 1,
            style: TextStyle(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
