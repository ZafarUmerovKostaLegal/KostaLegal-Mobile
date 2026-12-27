import 'package:flutter/material.dart';

import '../../../../core/widgets/app_sheet.dart';

import '../../domain/tt_access.dart';

class TimeTrackingSectionsSheet extends StatelessWidget {
  const TimeTrackingSectionsSheet({
    super.key,
    required this.tabs,
    required this.selected,
    this.title = 'Разделы',
  });

  final List<TimeTrackingTab> tabs;
  final TimeTrackingTab? selected;
  final String title;

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.apps_rounded,
      caption: 'Учёт времени',
      title: title,
      subtitle: 'Дополнительные разделы',
    ),
    body: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tab in tabs)
          AppSheetAction(
            icon: _iconFor(tab),
            label: timeTrackingTabLabel(tab),
            hint: _hintFor(tab),
            selected: tab == selected,
            onTap: () => Navigator.pop(context, tab),
          ),
      ],
    ),
    footer: const AppSheetCancelButton(),
  );

  String _hintFor(TimeTrackingTab tab) => switch (tab) {
    TimeTrackingTab.timesheet => 'Записи времени и таймер',
    TimeTrackingTab.expenses => 'Журнал расходов по проектам',
    TimeTrackingTab.reports => 'Отчёты и согласование',
    TimeTrackingTab.statistics => 'Часы и суммы по проектам и людям',
    TimeTrackingTab.invoices => 'Счета клиентам',
    TimeTrackingTab.clients => 'Клиенты и их проекты',
    TimeTrackingTab.projects => 'Проекты, бюджеты и ставки',
    TimeTrackingTab.users => 'Сотрудники и роли',
    TimeTrackingTab.settings => 'Задачи, команды, категории',
  };

  IconData _iconFor(TimeTrackingTab tab) => switch (tab) {
    TimeTrackingTab.timesheet => Icons.schedule_outlined,
    TimeTrackingTab.expenses => Icons.credit_card_outlined,
    TimeTrackingTab.reports => Icons.description_outlined,
    TimeTrackingTab.statistics => Icons.insights_outlined,
    TimeTrackingTab.invoices => Icons.receipt_long_outlined,
    TimeTrackingTab.clients => Icons.business_outlined,
    TimeTrackingTab.projects => Icons.folder_outlined,
    TimeTrackingTab.users => Icons.groups_outlined,
    TimeTrackingTab.settings => Icons.settings_outlined,
  };
}
