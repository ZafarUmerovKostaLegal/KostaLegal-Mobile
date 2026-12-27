import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/entities/outlook_calendar_event.dart';
import '../../domain/timesheet_dates.dart';
import 'timesheet_layout_density.dart';
import '../tt_palette.dart';

class TimesheetCalendarMonth extends StatelessWidget {
  const TimesheetCalendarMonth({
    super.key,
    required this.anchorDate,
    required this.hoursByDate,
    required this.eventsByDate,
    required this.onDateSelected,
    required this.onMonthShift,
    required this.onEventTap,
    required this.onMoreEvents,
    required this.isClosed,
    this.onPickDate,
    this.outlookConnected = false,
    this.outlookLoading = false,
    this.onConnectOutlook,
    this.onRefreshOutlook,
  });

  final DateTime anchorDate;
  final Map<String, int> hoursByDate;
  final Map<String, List<OutlookCalendarEvent>> eventsByDate;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<int> onMonthShift;
  final bool Function(String ymd) isClosed;
  final VoidCallback? onPickDate;
  final void Function(OutlookCalendarEvent event, DateTime day) onEventTap;
  final void Function(DateTime day, List<OutlookCalendarEvent> events)
  onMoreEvents;
  final bool outlookConnected;
  final bool outlookLoading;
  final VoidCallback? onConnectOutlook;
  final VoidCallback? onRefreshOutlook;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final density = TimesheetLayoutDensity.of(context);
    final monthStart = DateTime(anchorDate.year, anchorDate.month, 1);
    final lead = monthStart.weekday - 1;
    final gridStart = TimesheetDates.addDays(monthStart, -lead);
    final selectedYmd = TimesheetDates.ymd(anchorDate);
    final todayYmd = TimesheetDates.ymd(DateTime.now());

    final outerPad = switch (density) {
      TimesheetDensity.tiny => const EdgeInsets.fromLTRB(6, 0, 6, 4),
      TimesheetDensity.compact => const EdgeInsets.fromLTRB(8, 0, 8, 4),
      TimesheetDensity.comfortable => const EdgeInsets.fromLTRB(10, 0, 10, 6),
    };
    final innerPad = switch (density) {
      TimesheetDensity.tiny => const EdgeInsets.fromLTRB(4, 2, 4, 4),
      TimesheetDensity.compact => const EdgeInsets.fromLTRB(5, 3, 5, 5),
      TimesheetDensity.comfortable => const EdgeInsets.fromLTRB(6, 4, 6, 6),
    };
    final headerH = switch (density) {
      TimesheetDensity.tiny => 32.0,
      TimesheetDensity.compact => 34.0,
      TimesheetDensity.comfortable => 36.0,
    };
    final weekdayH = density == TimesheetDensity.tiny ? 14.0 : 18.0;
    final gap = density == TimesheetDensity.comfortable ? 2.0 : 1.0;
    final cellGap = density == TimesheetDensity.tiny ? 1.0 : 2.0;

    return Padding(
      padding: outerPad,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.ttBorder),
        ),
        child: Padding(
          padding: innerPad,
          child: Column(
            children: [
              SizedBox(
                height: headerH,
                child: Row(
                  children: [
                    _HeaderIcon(
                      icon: Icons.chevron_left_rounded,
                      onPressed: () => onMonthShift(-1),
                      size: headerH,
                    ),
                    Expanded(
                      child: Text(
                        '${TimesheetDates.monthsNominative[anchorDate.month - 1]} '
                        '${anchorDate.year}',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: scheme.ttTextStrong,
                          fontWeight: FontWeight.w700,
                          fontSize: density == TimesheetDensity.tiny
                              ? 13
                              : null,
                        ),
                      ),
                    ),
                    if (onPickDate != null)
                      _HeaderIcon(
                        icon: Icons.calendar_today_outlined,
                        onPressed: onPickDate!,
                        size: headerH,
                        iconSize: 16,
                      ),
                    _HeaderIcon(
                      icon: Icons.chevron_right_rounded,
                      onPressed: () => onMonthShift(1),
                      size: headerH,
                    ),
                    if (outlookLoading)
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: SizedBox(
                          width: 14,
                          height: 14,
                          child: AppSpinner(strokeWidth: 2),
                        ),
                      )
                    else if (!outlookConnected && onConnectOutlook != null)
                      TextButton(
                        onPressed: onConnectOutlook,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 28),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          density == TimesheetDensity.tiny ? 'O365' : 'Outlook',
                          style: const TextStyle(fontSize: 12),
                        ),
                      )
                    else if (outlookConnected && onRefreshOutlook != null)
                      _HeaderIcon(
                        icon: Icons.refresh_rounded,
                        onPressed: onRefreshOutlook!,
                        size: headerH,
                        iconSize: 16,
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: weekdayH,
                child: Row(
                  children: TimesheetDates.weekdaysShort
                      .map(
                        (d) => Expanded(
                          child: Text(
                            density == TimesheetDensity.tiny && d.isNotEmpty
                                ? String.fromCharCode(d.runes.first)
                                : d,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontSize: density == TimesheetDensity.tiny
                                      ? 9
                                      : 10,
                                  height: 1,
                                ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              SizedBox(height: gap),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cellH = constraints.maxHeight / 6;
                    final showChips =
                        cellH >=
                        (density == TimesheetDensity.comfortable ? 56 : 64);
                    final showHours =
                        cellH >= (density == TimesheetDensity.tiny ? 28 : 34);

                    return Column(
                      children: [
                        for (var row = 0; row < 6; row++)
                          Expanded(
                            child: Row(
                              children: [
                                for (var col = 0; col < 7; col++)
                                  Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        right: col == 6 ? 0 : cellGap,
                                        bottom: row == 5 ? 0 : cellGap,
                                      ),
                                      child: _DayCell(
                                        date: TimesheetDates.addDays(
                                          gridStart,
                                          row * 7 + col,
                                        ),
                                        month: anchorDate.month,
                                        selectedYmd: selectedYmd,
                                        todayYmd: todayYmd,
                                        hoursByDate: hoursByDate,
                                        eventsByDate: eventsByDate,
                                        showChips: showChips,
                                        showHours: showHours,
                                        dense:
                                            density !=
                                            TimesheetDensity.comfortable,
                                        onSelect: onDateSelected,
                                        onEventTap: onEventTap,
                                        onMoreEvents: onMoreEvents,
                                        isClosed: isClosed,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({
    required this.icon,
    required this.onPressed,
    required this.size,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints(minWidth: size, minHeight: size),
      onPressed: onPressed,
      icon: AppIcon(icon, size: iconSize),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.month,
    required this.selectedYmd,
    required this.todayYmd,
    required this.hoursByDate,
    required this.eventsByDate,
    required this.showChips,
    required this.showHours,
    required this.dense,
    required this.onSelect,
    required this.onEventTap,
    required this.onMoreEvents,
    required this.isClosed,
  });

  final DateTime date;
  final int month;
  final String selectedYmd;
  final String todayYmd;
  final Map<String, int> hoursByDate;
  final Map<String, List<OutlookCalendarEvent>> eventsByDate;
  final bool showChips;
  final bool showHours;
  final bool dense;
  final bool Function(String ymd) isClosed;
  final ValueChanged<DateTime> onSelect;
  final void Function(OutlookCalendarEvent event, DateTime day) onEventTap;
  final void Function(DateTime day, List<OutlookCalendarEvent> events)
  onMoreEvents;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ymd = TimesheetDates.ymd(date);
    final inMonth = date.month == month;
    final selected = ymd == selectedYmd;
    final isToday = ymd == todayYmd;
    final closed = isClosed(ymd);
    final seconds = hoursByDate[ymd] ?? 0;
    final events = eventsByDate[ymd] ?? const <OutlookCalendarEvent>[];
    final isWeekend = date.weekday >= DateTime.saturday;
    final visible = events.take(OutlookCalendarHelpers.monthCellCap);
    final more = events.length - OutlookCalendarHelpers.monthCellCap;
    final radius = dense ? 6.0 : 8.0;

    return Material(
      key: ValueKey('month-day-$ymd'),
      color: closed
          ? scheme.ttClosedSoft.withValues(alpha: inMonth ? 1 : 0.45)
          : selected
          ? scheme.primary.withValues(alpha: 0.10)
          : (inMonth ? scheme.surface : scheme.ttSubtle),
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: () => onSelect(date),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              width: dense ? 0.8 : 1,
              color: selected
                  ? scheme.primary
                  : (isToday
                        ? scheme.primary.withValues(alpha: 0.35)
                        : closed
                        ? scheme.ttClosedBorder.withValues(
                            alpha: inMonth ? 0.7 : 0.35,
                          )
                        : scheme.ttBorder),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(dense ? 2 : 3, 1, dense ? 2 : 3, 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${date.day}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: dense ? 10 : 11,
                    height: 1.05,
                    color: !inMonth
                        ? scheme.ttTextSoft
                        : (isWeekend
                              ? scheme.ttTextMuted
                              : scheme.ttTextStrong),
                  ),
                ),
                Expanded(
                  child: events.isEmpty
                      ? const SizedBox.shrink()
                      : showChips
                      ? ClipRect(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final ev in visible)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 1),
                                  child: GestureDetector(
                                    onTap: () => onEventTap(ev, date),
                                    child: _EventChip(event: ev),
                                  ),
                                ),
                              if (more > 0)
                                GestureDetector(
                                  onTap: () => onMoreEvents(date, events),
                                  child: Text(
                                    '+$more',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.primary,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        )
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              for (
                                var i = 0;
                                i < events.length.clamp(0, dense ? 2 : 3);
                                i++
                              )
                                Container(
                                  width: dense ? 5 : 6,
                                  height: dense ? 5 : 6,
                                  margin: const EdgeInsets.only(right: 2),
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              if (events.length > (dense ? 2 : 3))
                                Text(
                                  '+${events.length - (dense ? 2 : 3)}',
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.primary,
                                    height: 1,
                                  ),
                                ),
                            ],
                          ),
                        ),
                ),
                if (showHours && seconds > 0)
                  Text(
                    TimesheetDates.formatClock(seconds),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: dense ? 7.5 : 8.5,
                      height: 1.05,
                      fontWeight: FontWeight.w700,
                      color: selected ? scheme.primary : scheme.ttTextMedium,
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

class _EventChip extends StatelessWidget {
  const _EventChip({required this.event});

  final OutlookCalendarEvent event;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final time = OutlookCalendarHelpers.formatStartTime(event);
    final label = time.isEmpty
        ? event.displaySubject
        : '$time ${event.displaySubject}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      decoration: BoxDecoration(
        color: scheme.ttAccentSoft,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 8,
          fontWeight: FontWeight.w600,
          color: scheme.ttOnAccentSoft,
          height: 1.05,
        ),
      ),
    );
  }
}
