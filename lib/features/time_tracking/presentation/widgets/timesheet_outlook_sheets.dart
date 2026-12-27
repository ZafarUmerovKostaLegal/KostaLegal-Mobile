import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/outlook_calendar_event.dart';
import '../../domain/timesheet_dates.dart';

Future<void> showOutlookDayAgenda({
  required BuildContext context,
  required DateTime day,
  required List<OutlookCalendarEvent> events,
  required void Function(OutlookCalendarEvent event) onAddTime,
}) {
  return showAppSheet<void>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.event_note_outlined,
        caption: 'Outlook',
        title: TimesheetDates.formatDayHeading(day),
        subtitle: 'Событий: ${events.length}',
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final ev in events)
            AppSheetAction(
              icon: Icons.event_outlined,
              label: ev.displaySubject,
              hint: OutlookCalendarHelpers.formatStartTime(ev).isEmpty
                  ? 'Весь день'
                  : OutlookCalendarHelpers.formatStartTime(ev),
              trailing: AppIcon(
                Icons.add_circle_outline_rounded,
                size: 20,
                color: Theme.of(ctx).colorScheme.primary,
              ),
              onTap: () {
                Navigator.pop(ctx);
                onAddTime(ev);
              },
            ),
        ],
      ),
      footer: const AppSheetCancelButton(label: 'Закрыть'),
    ),
  );
}

Future<void> showOutlookEventActions({
  required BuildContext context,
  required OutlookCalendarEvent event,
  required DateTime day,
  required VoidCallback onAddTime,
}) async {
  final time = OutlookCalendarHelpers.formatStartTime(event);
  final dayLabel = TimesheetDates.formatDayHeading(day);
  final add = await showAppActionSheet<bool>(
    context: context,
    useRootNavigator: true,
    icon: Icons.event_outlined,
    caption: 'Событие Outlook',
    title: event.displaySubject,
    subtitle: time.isEmpty ? 'Весь день · $dayLabel' : '$time · $dayLabel',
    actions: const [
      AppSheetActionItem(
        value: true,
        icon: Icons.more_time_rounded,
        label: 'Добавить время',
        hint: 'Создать запись по этому событию',
        emphasize: true,
      ),
    ],
  );
  if (add == true) onAddTime();
}
