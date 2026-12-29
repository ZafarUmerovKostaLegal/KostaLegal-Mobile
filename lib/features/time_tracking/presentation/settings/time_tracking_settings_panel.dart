import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../time_tracking_composition.dart';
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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: AppSegmentedControl<int>(
            segments: [
              for (final (i, label) in [
                'Задачи',
                'Категории',
                'Команды',
                if (_firmBanks != null) 'Реквизиты',
              ].indexed)
                ButtonSegment(value: i, label: Text(label)),
            ],
            selected: {_tab},
            onSelectionChanged: (value) => setState(() => _tab = value.first),
          ),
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
