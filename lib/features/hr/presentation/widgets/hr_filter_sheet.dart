import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/hr_logic.dart';

Future<HrFilter?> showHrFilterSheet(
  BuildContext context,
  HrFilter filter, {
  required List<String> positions,
  required List<String> roles,
}) => showAppSheet<HrFilter>(
  context: context,
  builder: (_) =>
      _FilterSheet(filter: filter, positions: positions, roles: roles),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.filter,
    required this.positions,
    required this.roles,
  });

  final HrFilter filter;
  final List<String> positions;
  final List<String> roles;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _position = widget.filter.position;
  late String _role = widget.filter.role;
  late HrSort _sort = widget.filter.sort;

  Future<String?> _pick(
    String title,
    String all,
    List<String> values,
    String current,
  ) => showAppActionSheet<String>(
    context: context,
    title: title,
    caption: 'Фильтр',
    icon: Icons.filter_list_rounded,
    actions: [
      for (final value in ['', ...values])
        AppSheetActionItem(
          value: value,
          icon: value.isEmpty ? Icons.groups_outlined : Icons.badge_outlined,
          label: value.isEmpty ? all : value,
          selected: value == current,
        ),
    ],
  );

  Future<void> _pickPosition() async {
    final value = await _pick(
      'Должность',
      'Все должности',
      widget.positions,
      _position,
    );
    if (value != null && mounted) setState(() => _position = value);
  }

  Future<void> _pickRole() async {
    final value = await _pick('Доступ', 'Любой доступ', widget.roles, _role);
    if (value != null && mounted) setState(() => _role = value);
  }

  Future<void> _pickSort() async {
    final value = await showAppActionSheet<HrSort>(
      context: context,
      title: 'Сортировка',
      caption: 'Порядок списка',
      icon: Icons.sort_rounded,
      actions: [
        for (final sort in HrSort.values)
          AppSheetActionItem(
            value: sort,
            icon: switch (sort) {
              HrSort.name => Icons.sort_by_alpha_rounded,
              HrSort.position => Icons.badge_outlined,
              HrSort.newest => Icons.schedule_rounded,
            },
            label: sort.label,
            selected: sort == _sort,
          ),
      ],
    );
    if (value != null && mounted) setState(() => _sort = value);
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: const AppSheetHeader(
      icon: Icons.tune_rounded,
      title: 'Фильтр и сортировка',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppLabeledField(
          label: 'Должность',
          child: AppPickerField(
            value: _position.isEmpty ? null : _position,
            placeholder: 'Все должности',
            onTap: _pickPosition,
            onClear: _position.isEmpty
                ? null
                : () => setState(() => _position = ''),
          ),
        ),
        const SizedBox(height: 14),
        AppLabeledField(
          label: 'Доступ',
          child: AppPickerField(
            value: _role.isEmpty ? null : _role,
            placeholder: 'Любой доступ',
            onTap: _pickRole,
            onClear: _role.isEmpty ? null : () => setState(() => _role = ''),
          ),
        ),
        const SizedBox(height: 14),
        AppLabeledField(
          label: 'Сортировка',
          child: AppPickerField(
            value: _sort.label,
            placeholder: '',
            onTap: _pickSort,
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      secondaryLabel: 'Сбросить',
      onSecondary: () => Navigator.pop(context, const HrFilter()),
      primaryLabel: 'Показать',
      onPrimary: () => Navigator.pop(
        context,
        HrFilter(position: _position, role: _role, sort: _sort),
      ),
    ),
  );
}
