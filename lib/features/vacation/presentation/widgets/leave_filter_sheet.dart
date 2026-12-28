import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/leave_filters.dart';
import '../../domain/utils/vacation_logic.dart';

Future<LeaveFilters?> showLeaveFilterSheet(
  BuildContext context, {
  required LeaveFilters filters,
  required LeaveFilterOptions options,
  required List<LeaveKind> kinds,
}) => showAppSheet<LeaveFilters>(
  context: context,
  builder: (_) =>
      _LeaveFilterSheet(filters: filters, options: options, kinds: kinds),
);

class _LeaveFilterSheet extends StatefulWidget {
  const _LeaveFilterSheet({
    required this.filters,
    required this.options,
    required this.kinds,
  });

  final LeaveFilters filters;
  final LeaveFilterOptions options;
  final List<LeaveKind> kinds;

  @override
  State<_LeaveFilterSheet> createState() => _LeaveFilterSheetState();
}

class _LeaveFilterSheetState extends State<_LeaveFilterSheet> {
  late LeaveFilters _filters = widget.filters;

  Widget _group<T>(
    String title,
    T value,
    List<(T, String)> options,
    ValueChanged<T> onChanged,
  ) => AppLabeledField(
    label: title,
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (option, label) in options)
          ChoiceChip(
            label: Text(label),
            selected: option == value,
            showCheckmark: false,
            onSelected: (_) => setState(() => onChanged(option)),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: const AppSheetHeader(
      icon: Icons.tune_rounded,
      caption: 'График отпусков',
      title: 'Фильтры заявок',
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Показать',
      secondaryLabel: 'Сбросить',
      onSecondary: () => Navigator.of(context).pop(const LeaveFilters()),
      onPrimary: () => Navigator.of(context).pop(_filters),
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _group('Порядок', _filters.sort, const [
          (LeaveSort.submitted, 'Сначала новые'),
          (LeaveSort.start, 'По дате начала'),
        ], (value) => _filters = _filters.copyWith(sort: value)),
        _group<String?>('Вид отсутствия', _filters.kind, [
          (null, 'Любой'),
          for (final kind in widget.options.kinds)
            (kind, leaveKindLabel(kind, 0, widget.kinds)),
        ], (value) => _filters = _filters.copyWith(kind: () => value)),
        _group<String?>('Партнёр', _filters.partner, [
          (null, 'Любой'),
          ...widget.options.partners,
        ], (value) => _filters = _filters.copyWith(partner: () => value)),
        _group<String?>('Месяц', _filters.month, [
          (null, 'Любой'),
          for (final month in widget.options.months)
            (month, leaveMonthLabel(month)),
        ], (value) => _filters = _filters.copyWith(month: () => value)),
      ],
    ),
  );
}
