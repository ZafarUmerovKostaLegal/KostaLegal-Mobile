import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_sheet.dart';
import '../../domain/equipment_score.dart';
import '../../domain/inventory_logic.dart';
import '../../domain/inventory_models.dart';
import '../bloc/inventory_cubit.dart';
import '../inventory_ui.dart';
import 'inventory_people_sheet.dart';

class InventoryFiltersSheet extends StatefulWidget {
  const InventoryFiltersSheet({super.key});

  @override
  State<InventoryFiltersSheet> createState() => _InventoryFiltersSheetState();
}

class _InventoryFiltersSheetState extends State<InventoryFiltersSheet> {
  late final InventoryFilters _initial = context.inventory.state.filters;
  late String? _status = _initial.status;
  late int? _score = _initial.score;
  late ScoreSort? _sort = _initial.sort;
  late int? _assignedTo = _initial.assignedTo;
  late bool _archived = _initial.includeArchived;

  void _reset() => setState(() {
    _status = null;
    _score = null;
    _sort = null;
    _assignedTo = null;
    _archived = false;
  });

  void _apply() => Navigator.pop(
    context,
    InventoryFilters(
      categoryId: _initial.categoryId,
      status: _status,
      score: _score,
      sort: _sort,
      assignedTo: _assignedTo,
      includeArchived: _archived,
    ),
  );

  Future<void> _pickPerson(List<InventoryPerson> people) async {
    final person = await pickInventoryPerson(
      context,
      title: 'Закреплено за',
      people: people,
      selectedId: _assignedTo,
    );
    if (person != null && mounted) setState(() => _assignedTo = person.id);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<InventoryCubit>().state;
    return AppSheetLayout(
      bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      header: const AppSheetHeader(icon: Icons.tune_rounded, title: 'Фильтры'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppLabeledField(
            label: 'Статус',
            child: InventoryChoice<String>(
              options: [for (final s in state.statuses) (s.value, s.label)],
              isSelected: (v) => v == _status,
              onTap: (v) => setState(() => _status = _status == v ? null : v),
              colorOf: inventoryStatusColor,
            ),
          ),
          AppLabeledField(
            label: 'Оценка, баллы',
            child: InventoryChoice<int>(
              options: [for (var i = equipmentScoreMax; i > 0; i--) (i, '$i')],
              isSelected: (v) => v == _score,
              onTap: (v) => setState(() => _score = _score == v ? null : v),
              colorOf: (v) => inventoryTierColor(equipmentScoreTier(v).code),
            ),
          ),
          AppLabeledField(
            label: 'Сортировка',
            child: InventoryChoice<ScoreSort>(
              options: const [
                (ScoreSort.desc, 'Баллы ↓ по убыванию'),
                (ScoreSort.asc, 'Баллы ↑ по возрастанию'),
              ],
              isSelected: (v) => v == _sort,
              onTap: (v) => setState(() => _sort = _sort == v ? null : v),
            ),
          ),
          if (state.people.isNotEmpty)
            AppLabeledField(
              label: 'Закреплено за',
              child: AppPickerField(
                leading: Icons.person_outline_rounded,
                value: state.person(_assignedTo)?.label,
                placeholder: 'Все сотрудники',
                onTap: () => _pickPerson(state.people),
                onClear: () => setState(() => _assignedTo = null),
              ),
            ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _archived,
            onChanged: (value) => setState(() => _archived = value),
            title: Text(
              'С архивом',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: context.invScheme.onSurface,
              ),
            ),
            subtitle: const AppHint('Показывать технику из архива'),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        secondaryLabel: 'Сбросить',
        onSecondary: _reset,
        primaryLabel: 'Показать',
        onPrimary: _apply,
      ),
    );
  }
}
