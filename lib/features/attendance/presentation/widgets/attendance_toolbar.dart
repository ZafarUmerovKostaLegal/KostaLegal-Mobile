import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';

import '../../domain/utils/attendance_logic.dart';

class AttendanceToolbar extends StatelessWidget {
  const AttendanceToolbar({
    super.key,
    required this.dateFrom,
    required this.dateTo,
    required this.today,
    required this.selectedEmployees,
    required this.onPeriod,
    required this.onEmployees,
    this.onSettings,
  });

  final String dateFrom;
  final String dateTo;
  final String today;
  final int selectedEmployees;
  final void Function(String from, String to) onPeriod;
  final VoidCallback? onEmployees;
  final VoidCallback? onSettings;

  String get _caption {
    final quick = AttendanceQuickPeriod.match(dateFrom, dateTo, today);
    if (quick != null) return quick.label;
    if (dateFrom == dateTo) return 'День';
    return 'Период';
  }

  String get _title {
    if (dateFrom != dateTo) return formatPeriodHeading(dateFrom, dateTo);
    final heading = formatDayHeading(dateFrom);
    final year = ' ${parseYmd(today).year}';
    return heading.endsWith(year)
        ? heading.substring(0, heading.length - year.length)
        : heading;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final range = await showAttendancePeriodSheet(
                context: context,
                dateFrom: dateFrom,
                dateTo: dateTo,
                today: today,
              );
              if (range != null) onPeriod(range.$1, range.$2);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _caption,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: scheme.primary,
                    ),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const AppIcon(Icons.expand_more_rounded),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Badge(
          isLabelVisible: selectedEmployees > 0,
          label: Text('$selectedEmployees'),
          child: IconButton.filledTonal(
            tooltip: 'Сотрудники',
            onPressed: onEmployees,
            icon: const AppIcon(Icons.person_search_outlined),
          ),
        ),
        if (onSettings != null) ...[
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Настройки рабочего дня',
            onPressed: onSettings,
            icon: const AppIcon(Icons.tune_rounded),
          ),
        ],
      ],
    );
  }
}

Future<(String, String)?> showAttendancePeriodSheet({
  required BuildContext context,
  required String dateFrom,
  required String dateTo,
  required String today,
}) {
  return showAppSheet<(String, String)>(
    context: context,
    builder: (sheetContext) {
      final quick = AttendanceQuickPeriod.match(dateFrom, dateTo, today);
      final icons = {
        AttendanceQuickPeriod.today: Icons.today_rounded,
        AttendanceQuickPeriod.week: Icons.view_week_outlined,
        AttendanceQuickPeriod.month: Icons.calendar_month_outlined,
        AttendanceQuickPeriod.prevMonth: Icons.history_rounded,
      };
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.calendar_month_outlined,
          caption: 'Посещаемость',
          title: 'Период',
          subtitle: _rangeLabel((dateFrom, dateTo)),
        ),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final p in AttendanceQuickPeriod.values)
              AppSheetAction(
                icon: icons[p]!,
                label: p.label,
                hint: _rangeLabel(p.range(today)),
                selected: quick == p,
                onTap: () => Navigator.of(sheetContext).pop(p.range(today)),
              ),
            const AppSheetDivider(),
            AppSheetAction(
              icon: Icons.date_range_rounded,
              label: 'Выбрать даты…',
              hint: quick == null
                  ? _rangeLabel((dateFrom, dateTo))
                  : 'Произвольный диапазон',
              selected: quick == null,
              onTap: () async {
                final last = parseYmd(today);
                DateTime clamp(String ymd) {
                  final d = parseYmd(ymd);
                  return d.isAfter(last) ? last : d;
                }

                final range = await showAppDateRangePicker(
                  context: sheetContext,
                  firstDate: DateTime(last.year - 2),
                  lastDate: last,
                  initialDateRange: DateTimeRange(
                    start: clamp(dateFrom),
                    end: clamp(dateTo),
                  ),
                  helpText: 'Период посещаемости',
                  saveText: 'Показать',
                );
                if (range == null || !sheetContext.mounted) return;
                Navigator.of(
                  sheetContext,
                ).pop((toYmd(range.start), toYmd(range.end)));
              },
            ),
          ],
        ),
        footer: const AppSheetCancelButton(),
      );
    },
  );
}

String _rangeLabel((String, String) r) =>
    r.$1 == r.$2 ? formatDayHeading(r.$1) : formatPeriodHeading(r.$1, r.$2);
