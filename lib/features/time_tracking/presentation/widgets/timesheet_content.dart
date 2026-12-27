import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../domain/entities/outlook_calendar_event.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/timesheet_dates.dart';
import '../bloc/timesheet_state.dart';
import '../tt_outlook_calendar_controller.dart';
import 'timesheet_calendar_month.dart';
import 'timesheet_closed_days.dart';
import 'timesheet_entry_card.dart';
import 'timesheet_footer.dart';
import 'timesheet_layout_density.dart';
import 'timesheet_outlook_sheets.dart';
import 'timesheet_toolbar.dart';
import 'timesheet_view_switcher.dart';
import 'timesheet_week_strip.dart';
import '../tt_palette.dart';

class TimesheetContent extends StatelessWidget {
  const TimesheetContent({
    super.key,
    required this.state,
    required this.embedded,
    required this.searchController,
    required this.billableOnly,
    required this.onBillableOnlyChanged,
    required this.onSelectDate,
    required this.onSelectCalendarDay,
    required this.onShift,
    required this.onPickDate,
    required this.onViewChanged,
    required this.onRefresh,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onStartTimer,
    this.outlook,
    this.onAddFromOutlook,
    this.onUnlocked,
  });

  final TimesheetReady state;
  final bool embedded;
  final TextEditingController searchController;
  final bool billableOnly;
  final ValueChanged<bool> onBillableOnlyChanged;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<DateTime> onSelectCalendarDay;
  final ValueChanged<int> onShift;
  final VoidCallback onPickDate;
  final ValueChanged<TimesheetViewMode> onViewChanged;
  final RefreshCallback onRefresh;
  final VoidCallback onAdd;
  final ValueChanged<TimeEntry> onEdit;
  final ValueChanged<TimeEntry> onDelete;
  final ValueChanged<TimeEntry> onStartTimer;
  final TtOutlookCalendarController? outlook;
  final void Function(OutlookCalendarEvent event, DateTime day)?
  onAddFromOutlook;
  final VoidCallback? onUnlocked;

  Map<String, int> get _hoursByDate {
    final map = <String, int>{};
    for (final e in state.weekEntries) {
      map[e.workDate] = (map[e.workDate] ?? 0) + e.durationSeconds;
    }
    return map;
  }

  Iterable<DateTime> get _visibleDays {
    if (state.viewMode == TimesheetViewMode.calendar) {
      final first = DateTime(state.anchorDate.year, state.anchorDate.month);
      final start = TimesheetDates.startOfWeek(first);
      return [for (var i = 0; i < 42; i++) TimesheetDates.addDays(start, i)];
    }
    final start = TimesheetDates.startOfWeek(state.anchorDate);
    return [for (var i = 0; i < 7; i++) TimesheetDates.addDays(start, i)];
  }

  @override
  Widget build(BuildContext context) {
    final calendar = state.viewMode == TimesheetViewMode.calendar;
    final showWeekStrip =
        state.viewMode == TimesheetViewMode.day ||
        state.viewMode == TimesheetViewMode.week;
    final hoursByDate = _hoursByDate;
    final hasClosedDays = _visibleDays.any(
      (day) => state.isDayClosed(TimesheetDates.ymd(day)),
    );
    void explainLock() => showClosedDaysInfo(
      context,
      weekSubmitted: state.weekSubmitted,
      canOverride: state.canOverrideLock,
      onUnlocked: state.editsBlocked ? onUnlocked : null,
    );
    final legend = ClosedDaysLegend(
      canOverride: state.canOverrideLock,
      onTap: explainLock,
    );

    Widget body() {
      return Column(
        children: [
          if (showWeekStrip)
            TimesheetWeekStrip(
              anchorDate: state.anchorDate,
              hoursByDate: hoursByDate,
              onDateSelected: onSelectDate,
              isClosed: state.isDayClosed,
            ),
          if (showWeekStrip && hasClosedDays) legend,
          if (calendar)
            Expanded(
              child: _OutlookCalendarSection(
                outlook: outlook,
                anchorDate: state.anchorDate,
                hoursByDate: hoursByDate,
                onShift: onShift,
                onSelectCalendarDay: onSelectCalendarDay,
                onPickDate: onPickDate,
                onAddFromOutlook: onAddFromOutlook,
                isClosed: state.isDayClosed,
              ),
            )
          else
            Expanded(
              child: ListenableBuilder(
                listenable: searchController,
                builder: (context, _) => TimesheetEntriesList(
                  entries: _visibleEntries(),
                  filtered:
                      billableOnly || searchController.text.trim().isNotEmpty,
                  showDate: state.viewMode == TimesheetViewMode.week,
                  busy: state.busy,
                  timerRunning: state.runningTimer != null,
                  editsBlocked: state.editsBlocked,
                  onRefresh: onRefresh,
                  onEdit: onEdit,
                  onDelete: onDelete,
                  onStartTimer: onStartTimer,
                ),
              ),
            ),
          if (calendar && hasClosedDays) legend,
          if (calendar)
            _OutlookEventsBottomBar(
              day: state.anchorDate,
              outlook: outlook,
              busy: state.busy,
              periodLocked: state.editsBlocked,
              timerRunning: state.runningTimer != null,
              dayTotalSeconds: state.dayTotalSeconds,
              onAdd: onAdd,
              onExplainLock: explainLock,
              onAddFromOutlook: onAddFromOutlook,
            )
          else
            _StatsWithAddFab(
              dayTotalSeconds: state.dayTotalSeconds,
              weekTotalSeconds: state.weekTotalSeconds,
              busy: state.busy,
              periodLocked: state.editsBlocked,
              timerRunning: state.runningTimer != null,
              onAdd: onAdd,
              onExplainLock: explainLock,
            ),
        ],
      );
    }

    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          if (!embedded) SizedBox(height: MediaQuery.paddingOf(context).top),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: [
                    TimesheetViewSwitcher(
                      mode: state.viewMode,
                      onChanged: onViewChanged,
                    ),
                    if (state.viewMode != TimesheetViewMode.calendar)
                      TimesheetToolbar(
                        anchorDate: state.anchorDate,
                        viewMode: state.viewMode,
                        onShift: onShift,
                        onPickDate: onPickDate,
                        searchController: searchController,
                        billableOnly: billableOnly,
                        onBillableOnlyChanged: onBillableOnlyChanged,
                      ),
                    Expanded(child: body()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<TimeEntry> _visibleEntries() {
    final source = state.viewMode == TimesheetViewMode.week
        ? state.weekEntries
        : state.dayEntries;
    final query = searchController.text.trim().toLowerCase();
    return source
        .where((entry) {
          if (billableOnly && !entry.isBillable) return false;
          if (query.isEmpty) return true;
          return [
            entry.description ?? '',
            entry.projectName ?? '',
            entry.clientName ?? '',
            entry.workDate,
          ].join(' ').toLowerCase().contains(query);
        })
        .toList(growable: false);
  }
}

class _OutlookCalendarSection extends StatelessWidget {
  const _OutlookCalendarSection({
    required this.anchorDate,
    required this.hoursByDate,
    required this.onShift,
    required this.onSelectCalendarDay,
    required this.onPickDate,
    required this.isClosed,
    this.outlook,
    this.onAddFromOutlook,
  });

  final TtOutlookCalendarController? outlook;
  final DateTime anchorDate;
  final Map<String, int> hoursByDate;
  final ValueChanged<int> onShift;
  final ValueChanged<DateTime> onSelectCalendarDay;
  final VoidCallback onPickDate;
  final bool Function(String ymd) isClosed;
  final void Function(OutlookCalendarEvent event, DateTime day)?
  onAddFromOutlook;

  @override
  Widget build(BuildContext context) {
    Widget calendar({
      required Map<String, List<OutlookCalendarEvent>> eventsByDate,
      required bool connected,
      required bool loading,
      VoidCallback? onConnect,
      VoidCallback? onRefresh,
    }) {
      return TimesheetCalendarMonth(
        anchorDate: anchorDate,
        hoursByDate: hoursByDate,
        eventsByDate: eventsByDate,
        outlookConnected: connected,
        outlookLoading: loading,
        onMonthShift: onShift,
        isClosed: isClosed,
        onDateSelected: onSelectCalendarDay,
        onPickDate: onPickDate,
        onConnectOutlook: onConnect,
        onRefreshOutlook: onRefresh,
        onEventTap: (event, day) {
          showOutlookEventActions(
            context: context,
            event: event,
            day: day,
            onAddTime: () => onAddFromOutlook?.call(event, day),
          );
        },
        onMoreEvents: (day, events) {
          showOutlookDayAgenda(
            context: context,
            day: day,
            events: events,
            onAddTime: (ev) => onAddFromOutlook?.call(ev, day),
          );
        },
      );
    }

    final o = outlook;
    if (o == null) {
      return calendar(eventsByDate: const {}, connected: false, loading: false);
    }
    return ListenableBuilder(
      listenable: o,
      builder: (context, _) => calendar(
        eventsByDate: o.eventsByDay,
        connected: o.connected,
        loading: o.loading,
        onConnect: () async {
          final ok = await o.connect();
          if (context.mounted && !ok && o.error != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(o.error!)));
          }
        },
        onRefresh: () => o.refreshForMonth(anchorDate),
      ),
    );
  }
}

class _OutlookEventsBottomBar extends StatelessWidget {
  const _OutlookEventsBottomBar({
    required this.day,
    required this.busy,
    required this.periodLocked,
    required this.timerRunning,
    required this.dayTotalSeconds,
    required this.onAdd,
    required this.onExplainLock,
    this.outlook,
    this.onAddFromOutlook,
  });

  final DateTime day;
  final TtOutlookCalendarController? outlook;
  final bool busy;
  final bool periodLocked;
  final bool timerRunning;
  final int dayTotalSeconds;
  final VoidCallback onAdd;
  final VoidCallback onExplainLock;
  final void Function(OutlookCalendarEvent event, DateTime day)?
  onAddFromOutlook;

  @override
  Widget build(BuildContext context) {
    final canAdd = !busy && !periodLocked && !timerRunning;
    final scheme = Theme.of(context).colorScheme;
    final density = TimesheetLayoutDensity.of(context);
    final tiny = density == TimesheetDensity.tiny;
    final eventsH = switch (density) {
      TimesheetDensity.tiny => 40.0,
      TimesheetDensity.compact => 48.0,
      TimesheetDensity.comfortable => 56.0,
    };

    Widget panel({
      required bool connected,
      required bool loading,
      required List<OutlookCalendarEvent> events,
      String? error,
      VoidCallback? onConnect,
      VoidCallback? onRefresh,
    }) {
      Widget eventsBody() {
        if (!connected) {
          return _BottomHint(
            height: eventsH,
            text: tiny
                ? 'Подключите Outlook'
                : 'Подключите Outlook, чтобы видеть события дня',
            actionLabel: onConnect == null ? null : 'Подключить',
            onAction: onConnect,
          );
        }
        if (error != null && events.isEmpty) {
          return _BottomHint(
            height: eventsH,
            text: 'Не удалось загрузить события',
          );
        }
        if (events.isEmpty) {
          return _BottomHint(
            height: eventsH,
            text: 'Нет событий Outlook на этот день',
          );
        }
        if (tiny) {
          return Material(
            color: scheme.ttAccentSoft,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => showOutlookDayAgenda(
                context: context,
                day: day,
                events: events,
                onAddTime: (ev) => onAddFromOutlook?.call(ev, day),
              ),
              child: SizedBox(
                height: eventsH,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      Text(
                        '${events.length}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          events.first.displaySubject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: scheme.ttOnAccentSoft,
                          ),
                        ),
                      ),
                      AppIcon(
                        Icons.chevron_right_rounded,
                        color: scheme.primary,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        return SizedBox(
          height: eventsH,
          child: EdgeBleed(
            extent: tiny ? 8 : 10,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: tiny ? 8 : 10),
              itemCount: events.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final ev = events[index];
                final time = OutlookCalendarHelpers.formatStartTime(ev);
                return _OutlookEventCard(
                  subject: ev.displaySubject,
                  timeLabel: time.isEmpty ? 'Весь день' : time,
                  compact: density == TimesheetDensity.compact,
                  onTap: () => onAddFromOutlook?.call(ev, day),
                );
              },
            ),
          ),
        );
      }

      return Material(
        color: scheme.surface,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              tiny ? 8 : 10,
              tiny ? 6 : 8,
              tiny ? 8 : 10,
              tiny ? 6 : 8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    AppIcon(
                      Icons.event_available_outlined,
                      size: 16,
                      color: connected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        TimesheetDates.formatDayHeading(day),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: tiny ? 12.5 : 13,
                          letterSpacing: -0.1,
                          color: scheme.ttTextStrong,
                        ),
                      ),
                    ),
                    Text(
                      TimesheetDates.formatClock(dayTotalSeconds),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: scheme.primary,
                      ),
                    ),
                    if (loading) ...[
                      const SizedBox(width: 8),
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: AppSpinner(strokeWidth: 2),
                      ),
                    ] else if (!connected && onConnect != null)
                      TextButton(
                        onPressed: onConnect,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text('Подключить'),
                      )
                    else if (connected && onRefresh != null)
                      IconButton(
                        tooltip: 'Обновить',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        onPressed: onRefresh,
                        icon: const AppIcon(Icons.refresh_rounded, size: 18),
                      ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: tiny ? 32 : 36,
                      height: tiny ? 32 : 36,
                      child: AppFab.small(
                        heroTag: 'timesheet_cal_add_fab',
                        onPressed: periodLocked
                            ? onExplainLock
                            : canAdd
                            ? onAdd
                            : null,
                        tooltip: periodLocked
                            ? 'День закрыт'
                            : timerRunning
                            ? 'Остановите таймер, чтобы добавить время'
                            : 'Добавить время',
                        backgroundColor: periodLocked
                            ? scheme.ttClosedSoft
                            : canAdd
                            ? scheme.primary
                            : scheme.primary.withValues(alpha: 0.4),
                        foregroundColor: periodLocked
                            ? scheme.ttOnClosedSoft
                            : scheme.onPrimary,
                        child: AppIcon(
                          periodLocked
                              ? Icons.lock_outline_rounded
                              : Icons.add_rounded,
                          size: tiny ? 18 : 20,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: tiny ? 4 : 6),
                eventsBody(),
              ],
            ),
          ),
        ),
      );
    }

    final o = outlook;
    if (o == null) {
      return panel(connected: false, loading: false, events: const []);
    }
    return ListenableBuilder(
      listenable: o,
      builder: (context, _) => panel(
        connected: o.connected,
        loading: o.loading,
        events: o.eventsForDay(day),
        error: o.error,
        onConnect: () async {
          final ok = await o.connect();
          if (context.mounted && !ok && o.error != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(o.error!)));
          }
        },
        onRefresh: () => o.refreshForMonth(day),
      ),
    );
  }
}

class _BottomHint extends StatelessWidget {
  const _BottomHint({
    required this.text,
    this.height = 56,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final double height;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: scheme.ttSubtle,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.ttBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class _OutlookEventCard extends StatelessWidget {
  const _OutlookEventCard({
    required this.subject,
    required this.timeLabel,
    required this.onTap,
    this.compact = false,
  });

  final String subject;
  final String timeLabel;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.ttAccentSoft,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: compact ? 148 : 168,
          padding: EdgeInsets.fromLTRB(
            compact ? 8 : 10,
            compact ? 6 : 8,
            compact ? 8 : 10,
            compact ? 6 : 8,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.ttAccentBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                timeLabel,
                style: TextStyle(
                  fontSize: compact ? 10 : 10.5,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 2),
              Expanded(
                child: Text(
                  subject,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 11.5 : 12,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                    color: scheme.ttOnAccentStrong,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TimesheetEntriesList extends StatelessWidget {
  const TimesheetEntriesList({
    super.key,
    required this.entries,
    required this.showDate,
    required this.busy,
    required this.timerRunning,
    required this.editsBlocked,
    required this.onRefresh,
    required this.onEdit,
    required this.onDelete,
    required this.onStartTimer,
    this.filtered = false,
  });

  final List<TimeEntry> entries;
  final bool filtered;
  final bool showDate;
  final bool busy;
  final bool timerRunning;
  final bool editsBlocked;
  final RefreshCallback onRefresh;
  final ValueChanged<TimeEntry> onEdit;
  final ValueChanged<TimeEntry> onDelete;
  final ValueChanged<TimeEntry> onStartTimer;

  @override
  Widget build(BuildContext context) {
    const physics = AlwaysScrollableScrollPhysics();
    final theme = Theme.of(context);
    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: entries.isEmpty
          ? ListView(
              physics: physics,
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
              children: [
                AppIcon(
                  filtered ? Icons.search_off_rounded : Icons.timer_outlined,
                  size: 48,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(height: 12),
                Text(
                  filtered
                      ? 'По вашему запросу ничего не найдено'
                      : 'Нет записей за этот период',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            )
          : ListView.builder(
              physics: physics,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              itemCount: entries.length,
              itemBuilder: (context, index) {
                final entry = entries[index];
                return TimesheetEntryCard(
                  key: ValueKey(entry.id),
                  entry: entry,
                  showDate: showDate,
                  timerRunning: timerRunning,
                  busy: busy,
                  editsBlocked: editsBlocked,
                  onStart: () => onStartTimer(entry),
                  onEdit: () => onEdit(entry),
                  onDelete: () => onDelete(entry),
                );
              },
            ),
    );
  }
}

class _StatsWithAddFab extends StatelessWidget {
  const _StatsWithAddFab({
    required this.dayTotalSeconds,
    required this.weekTotalSeconds,
    required this.busy,
    required this.periodLocked,
    required this.timerRunning,
    required this.onAdd,
    required this.onExplainLock,
  });

  final int dayTotalSeconds;
  final int weekTotalSeconds;
  final bool busy;
  final bool periodLocked;
  final bool timerRunning;
  final VoidCallback onAdd;
  final VoidCallback onExplainLock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final canAdd = !busy && !periodLocked && !timerRunning;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 4, 12, 8 + bottomInset),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 56),
            child: TimesheetFooter(
              dayTotalSeconds: dayTotalSeconds,
              weekTotalSeconds: weekTotalSeconds,
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Center(
              child: SizedBox.square(
                dimension: 46,
                child: AppFab(
                  heroTag: 'timesheet_add_time_fab',
                  onPressed: periodLocked
                      ? onExplainLock
                      : canAdd
                      ? onAdd
                      : null,
                  tooltip: periodLocked
                      ? 'День закрыт'
                      : timerRunning
                      ? 'Остановите таймер, чтобы добавить время'
                      : 'Добавить время',
                  elevation: 2,
                  highlightElevation: 4,
                  backgroundColor: periodLocked
                      ? scheme.ttClosedSoft
                      : canAdd
                      ? scheme.primary
                      : scheme.primary.withValues(alpha: 0.4),
                  foregroundColor: periodLocked
                      ? scheme.ttOnClosedSoft
                      : scheme.onPrimary,
                  child: AppIcon(
                    periodLocked
                        ? Icons.lock_outline_rounded
                        : Icons.add_rounded,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
