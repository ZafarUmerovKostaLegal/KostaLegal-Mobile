import 'package:flutter/material.dart';

import '../../domain/call_logic.dart';
import '../../domain/call_models.dart';

const _weekdays = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

class CallMonthGrid extends StatelessWidget {
  const CallMonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.byDay,
    required this.fileCounts,
    required this.onSelect,
    required this.onStep,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final Map<String, List<CallEvent>> byDay;
  final Map<String, int> fileCounts;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pad = month.weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((pad + days) / 7).ceil();
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (drag) {
          final velocity = drag.primaryVelocity ?? 0;
          if (velocity.abs() >= 200) onStep(velocity < 0 ? 1 : -1);
        },
        child: Column(
          children: [
            Row(
              children: [
                for (final (index, name) in _weekdays.indexed)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: index >= 5
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            for (var row = 0; row < rows; row++)
              Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: _cell(scheme, row * 7 + column - pad + 1, days),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(ColorScheme scheme, int day, int days) {
    if (day < 1 || day > days) return const SizedBox(height: 48);
    final date = DateTime(month.year, month.month, day);
    final key = callYmd(date);
    final calls = byDay[key]?.length ?? 0;
    final files = fileCounts[key] ?? 0;
    final active = date == selected;
    final current = date == today;
    final ink = active
        ? scheme.onPrimary
        : current
        ? scheme.primary
        : date.weekday > 5
        ? scheme.error.withValues(alpha: 0.8)
        : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        selected: active,
        label: [
          '$day',
          if (calls > 0) callCountLabel(calls),
          if (files > 0) 'файлов: $files',
        ].join(', '),
        excludeSemantics: true,
        button: true,
        child: Material(
          color: active ? scheme.primary : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: current && !active
                ? BorderSide(color: scheme.primary, width: 1.6)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('call-day-$key'),
            onTap: () => onSelect(date),
            child: SizedBox(
              height: 44,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.2,
                      fontWeight: active || current
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var dot = 0; dot < calls.clamp(0, 3); dot++)
                        _dot(active ? scheme.onPrimary : scheme.primary),
                      if (files > 0)
                        _dot(active ? scheme.onPrimary : scheme.tertiary),
                      if (calls == 0 && files == 0) const SizedBox(height: 5),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dot(Color color) => Container(
    width: 5,
    height: 5,
    margin: const EdgeInsets.symmetric(horizontal: 1),
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
