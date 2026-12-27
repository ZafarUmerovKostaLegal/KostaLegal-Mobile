import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/utils/vacation_logic.dart';

Future<(int, int)?> showVacationMonthPicker(
  BuildContext context, {
  required int year,
  required int month,
  required List<int> counts,
}) => showAppSheet<(int, int)>(
  context: context,
  builder: (_) => _MonthPicker(year: year, month: month, counts: counts),
);

class _MonthPicker extends StatefulWidget {
  const _MonthPicker({
    required this.year,
    required this.month,
    required this.counts,
  });

  final int year;
  final int month;
  final List<int> counts;

  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late int _year = widget.year;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppSheetLayout(
      bodyPadding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
      body: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Предыдущий год',
                onPressed: () => setState(() => _year--),
                icon: const AppIcon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  '$_year',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Следующий год',
                onPressed: () => setState(() => _year++),
                icon: const AppIcon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < 4; row++)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  for (var column = 0; column < 3; column++) ...[
                    if (column > 0) const SizedBox(width: 8),
                    Expanded(child: _month(scheme, row * 3 + column + 1)),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _month(ColorScheme scheme, int month) {
    final known = _year == widget.year;
    final selected = known && month == widget.month;
    final count = known ? widget.counts[month - 1] : 0;
    final ink = selected ? scheme.onPrimary : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primary : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, (_year, month)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: Text.rich(
                TextSpan(
                  text: ruMonths[month - 1],
                  children: [
                    if (count > 0)
                      TextSpan(
                        text: '  $count',
                        style: TextStyle(
                          fontSize: 12,
                          color: selected ? ink : scheme.primary,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
