import 'package:flutter/material.dart';

import '../../time_tracking_composition.dart';
import 'settings_widgets.dart';
import 'tt_expense_categories_panel.dart';
import 'tt_firm_banks_panel.dart';
import 'tt_tasks_panel.dart';
import 'tt_teams_panel.dart';

class TimeTrackingSettingsPanel extends StatefulWidget {
  const TimeTrackingSettingsPanel({super.key, required this.canManage});

  final bool canManage;

  @override
  State<TimeTrackingSettingsPanel> createState() =>
      _TimeTrackingSettingsPanelState();
}

class _TimeTrackingSettingsPanelState extends State<TimeTrackingSettingsPanel> {
  late final _firmBanks = TimeTrackingRouteDependencies.of(context).firmBanks;
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            'Справочники и доступ',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        TtSegmentedTabs(
          labels: [
            'Задачи',
            'Категории',
            'Команды',
            if (_firmBanks != null) 'Реквизиты',
          ],
          index: _tab,
          onChanged: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: [
              TtTasksPanel(canManage: widget.canManage),
              TtExpenseCategoriesPanel(canManage: widget.canManage),
              TtTeamsPanel(canManage: widget.canManage),
              if (_firmBanks != null)
                TtFirmBanksPanel(
                  canManage: widget.canManage,
                  repository: _firmBanks,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
