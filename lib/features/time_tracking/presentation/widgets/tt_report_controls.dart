import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_report_period.dart';
import '../tt_report_ui.dart';

class TtReportPeriodBar extends StatelessWidget {
  const TtReportPeriodBar({
    super.key,
    required this.filters,
    required this.today,
    required this.onChanged,
    this.caption = 'Отчёты',
  });

  final String caption;
  final TtReportFilters filters;
  final DateTime today;
  final ValueChanged<TtReportFilters> onChanged;

  Future<void> _choose(BuildContext context) async {
    final choice = await showAppActionSheet<Object>(
      context: context,
      icon: Icons.date_range_rounded,
      caption: caption,
      title: 'Период',
      actions: [
        for (final g in TtPeriodGranularity.values)
          AppSheetActionItem(
            value: g,
            icon: switch (g) {
              TtPeriodGranularity.week => Icons.view_week_outlined,
              TtPeriodGranularity.month => Icons.calendar_month_outlined,
              TtPeriodGranularity.quarter => Icons.grid_view_outlined,
              TtPeriodGranularity.year => Icons.calendar_today_outlined,
              TtPeriodGranularity.all => Icons.all_inclusive_rounded,
            },
            label: g.label,
            selected: !filters.isCustom && filters.granularity == g,
          ),
        AppSheetActionItem(
          value: 'custom',
          icon: Icons.edit_calendar_outlined,
          label: 'Свой период',
          hint: filters.isCustom
              ? ttPeriodLabel(filters.customFrom, filters.customTo)
              : null,
          selected: filters.isCustom,
          separated: true,
        ),
      ],
    );
    if (choice == null || !context.mounted) return;
    if (choice is TtPeriodGranularity) {
      onChanged(
        filters.copyWith(granularity: choice, customFrom: '', customTo: ''),
      );
      return;
    }
    final range = filters.range;
    final picked = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 2, 12, 31),
      initialDateRange: DateTimeRange(
        start: ttParseIsoDate(range.dateFrom) ?? today,
        end: ttParseIsoDate(range.dateTo) ?? today,
      ),
    );
    if (picked == null) return;
    onChanged(
      filters.copyWith(
        customFrom: ttIsoDate(picked.start),
        customTo: ttIsoDate(picked.end),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final locked = filters.section.isPartnerScoped;
    final range = filters.range;
    final canStep =
        !filters.isCustom && filters.granularity != TtPeriodGranularity.all;
    final title = ttFormatPeriodTitle(
      anchor: filters.anchor,
      granularity: filters.granularity,
      dateFrom: range.dateFrom,
      dateTo: range.dateTo,
      customRange: filters.isCustom,
    );
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: canStep ? () => onChanged(filters.shifted(-1)) : null,
            icon: const AppIcon(Icons.chevron_left_rounded),
            tooltip: 'Предыдущий период',
          ),
          Expanded(
            child: InkWell(
              onTap: locked ? null : () => _choose(context),
              borderRadius: BorderRadius.circular(10),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    if (!locked) ...[
                      const SizedBox(width: 2),
                      AppIcon(
                        Icons.arrow_drop_down_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (!filters.isCurrentPeriod(today))
            IconButton(
              onPressed: () => onChanged(
                filters.copyWith(anchor: today, customFrom: '', customTo: ''),
              ),
              icon: const AppIcon(Icons.today_rounded, size: 20),
              tooltip: 'Текущий период',
            ),
          IconButton(
            onPressed: canStep ? () => onChanged(filters.shifted(1)) : null,
            icon: const AppIcon(Icons.chevron_right_rounded),
            tooltip: 'Следующий период',
          ),
        ],
      ),
    );
  }
}
