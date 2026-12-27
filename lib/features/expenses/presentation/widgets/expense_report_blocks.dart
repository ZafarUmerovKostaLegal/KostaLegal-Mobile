import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../domain/expense_report.dart';
import '../expense_ui.dart';
import 'expense_record_tile.dart';

double _cents(double value) => (value * 100).round() / 100;

class ExpenseReportTotals extends StatelessWidget {
  const ExpenseReportTotals({
    super.key,
    required this.summary,
    required this.loaded,
  });

  final ExpenseReportSummary summary;
  final int loaded;

  @override
  Widget build(BuildContext context) {
    final total = summary.total;
    final tiles = [
      _Total(
        label: 'Сумма, UZS',
        value: compactUzs(total.uzs),
        hint: formatMoney(_cents(total.uzs)),
      ),
      _Total(
        label: 'Эквивалент, USD',
        value: '\$${formatMoney(total.usd.roundToDouble())}',
        hint: 'по курсам заявок',
      ),
      _Total(
        label: 'Заявок',
        value: '${total.count}',
        hint: 'из $loaded загруженных',
      ),
      _Total(
        label: 'Возмещаемые',
        value: '${summary.reimbursablePercent}%',
        hint: '${summary.reimbursableCount} из ${total.count}',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 640 ? 4 : 2;
        final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.hint});

  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ExpenseSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ],
      ),
    );
  }
}

class ExpenseBars extends StatefulWidget {
  const ExpenseBars({
    super.key,
    required this.title,
    required this.slices,
    this.limit = 10,
    this.latest = false,
    this.label,
  });

  final String title;
  final List<ExpenseSlice> slices;
  final int limit;
  final bool latest;
  final String Function(String label)? label;

  @override
  State<ExpenseBars> createState() => _ExpenseBarsState();
}

class _ExpenseBarsState extends State<ExpenseBars> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final slices = widget.slices;
    final hidden = slices.length - widget.limit;
    final shown = _all || hidden <= 0
        ? slices
        : widget.latest
        ? slices.sublist(hidden)
        : slices.sublist(0, widget.limit);
    var peak = 0.0;
    var total = 0.0;
    for (final s in slices) {
      if (s.uzs > peak) peak = s.uzs;
      total += s.uzs;
    }
    return ExpenseSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          for (final s in shown)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.label?.call(s.label) ?? s.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          compactUzs(s.uzs),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            total <= 0
                                ? '—'
                                : '${(100 * s.uzs / total).round()}%',
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ColoredBox(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.6,
                      ),
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: peak <= 0
                            ? 0
                            : (s.uzs / peak).clamp(0.0, 1.0),
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (hidden > 0) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => setState(() => _all = !_all),
              style: appButtonStyle,
              child: Text(
                _all ? 'Свернуть' : 'Показать все (${slices.length})',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
