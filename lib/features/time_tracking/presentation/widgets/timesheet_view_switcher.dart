import 'package:flutter/material.dart';

import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../domain/timesheet_dates.dart';
import 'timesheet_layout_density.dart';
import '../tt_palette.dart';

class TimesheetViewSwitcher extends StatelessWidget {
  const TimesheetViewSwitcher({
    super.key,
    required this.mode,
    required this.onChanged,
  });

  final TimesheetViewMode mode;
  final ValueChanged<TimesheetViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final density = TimesheetLayoutDensity.of(context);
    final outerPad = switch (density) {
      TimesheetDensity.tiny => const EdgeInsets.fromLTRB(8, 6, 8, 4),
      TimesheetDensity.compact => const EdgeInsets.fromLTRB(10, 6, 10, 6),
      TimesheetDensity.comfortable => const EdgeInsets.fromLTRB(12, 8, 12, 6),
    };
    final tabPad = switch (density) {
      TimesheetDensity.tiny => const EdgeInsets.symmetric(vertical: 7),
      TimesheetDensity.compact => const EdgeInsets.symmetric(vertical: 8),
      TimesheetDensity.comfortable => const EdgeInsets.symmetric(vertical: 8),
    };

    if (AppPlatform.isCupertino) {
      return Padding(
        padding: outerPad,
        child: SizedBox(
          width: double.infinity,
          child: AppSegmentedControl<TimesheetViewMode>(
            segments: const [
              ButtonSegment(value: TimesheetViewMode.day, label: Text('День')),
              ButtonSegment(
                value: TimesheetViewMode.week,
                label: Text('Неделя'),
              ),
              ButtonSegment(
                value: TimesheetViewMode.calendar,
                label: Text('Календарь'),
              ),
            ],
            selected: {mode},
            onSelectionChanged: (value) => onChanged(value.single),
          ),
        ),
      );
    }
    return Padding(
      padding: outerPad,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: scheme.ttTrack,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            _Tab(
              label: 'День',
              selected: mode == TimesheetViewMode.day,
              onTap: () => onChanged(TimesheetViewMode.day),
              scheme: scheme,
              padding: tabPad,
            ),
            _Tab(
              label: 'Неделя',
              selected: mode == TimesheetViewMode.week,
              onTap: () => onChanged(TimesheetViewMode.week),
              scheme: scheme,
              padding: tabPad,
            ),
            _Tab(
              label: density == TimesheetDensity.tiny ? 'Календ.' : 'Календарь',
              selected: mode == TimesheetViewMode.calendar,
              onTap: () => onChanged(TimesheetViewMode.calendar),
              scheme: scheme,
              padding: tabPad,
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.scheme,
    required this.padding,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme scheme;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? scheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: padding,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected ? scheme.onPrimary : scheme.ttTextSoft,
                fontWeight: FontWeight.w600,
                fontSize: 13,
                height: 1.25,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
