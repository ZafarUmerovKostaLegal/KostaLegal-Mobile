import 'package:flutter/material.dart';

import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_report_period.dart';

class TtReportKpi extends StatelessWidget {
  const TtReportKpi({
    super.key,
    required this.type,
    required this.totals,
    required this.rows,
  });

  final TtReportType type;
  final TtReportTotals? totals;
  final List<TtReportRow> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasAny = totals != null || rows.isNotEmpty;
    if (!hasAny) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.65),
        ),
      ),
      child: switch (type) {
        TtReportType.time => _TimeKpi(totals: totals, rows: rows),
        TtReportType.expenses => _ExpensesKpi(totals: totals, rows: rows),
        TtReportType.uninvoiced => _UninvoicedKpi(totals: totals, rows: rows),
        TtReportType.projectBudget => _BudgetKpi(totals: totals, rows: rows),
      },
    );
  }
}

class _TimeKpi extends StatelessWidget {
  const _TimeKpi({required this.totals, required this.rows});

  final TtReportTotals? totals;
  final List<TtReportRow> rows;

  @override
  Widget build(BuildContext context) {
    final total =
        totals?.totalHours ?? rows.fold<double>(0, (s, r) => s + r.totalHours);
    final billable =
        totals?.billableHours ??
        rows.fold<double>(0, (s, r) => s + r.billableHours);
    final nonBillable = (total - billable).clamp(0.0, double.infinity);
    final ratio = total > 0 ? (billable / total).clamp(0.0, 1.0) : 0.0;
    final pct = (ratio * 100).round();

    final amounts = _currencyAmounts(
      totals?.byCurrency,
      (b) => b.billableAmount > 0 ? b.billableAmount : b.totalAmount,
      rows,
      (r) => r.billableAmount > 0 ? r.billableAmount : r.totalAmount,
    );

    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Metric(
                label: 'ВСЕГО ЧАСОВ',
                value: ttFormatHours(total),
                prominent: true,
              ),
            ),
            Expanded(
              child: _Metric(
                label: 'ОПЛАЧИВАЕМЫЕ',
                value: '${ttFormatHours(billable)} ($pct%)',
                accent: scheme.primary,
                alignEnd: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation(scheme.primary),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Text(
              'Неоплач.: ${ttFormatHours(nonBillable)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 12),
            if (amounts.isNotEmpty) _CurrencyWrap(amounts: amounts),
          ],
        ),
      ],
    );
  }
}

class _ExpensesKpi extends StatelessWidget {
  const _ExpensesKpi({required this.totals, required this.rows});

  final TtReportTotals? totals;
  final List<TtReportRow> rows;

  @override
  Widget build(BuildContext context) {
    final totalAmounts = _currencyAmounts(
      totals?.byCurrency,
      (b) => b.totalAmount,
      rows,
      (r) => r.totalAmount,
    );
    final billableAmounts = _currencyAmounts(
      totals?.byCurrency,
      (b) => b.billableAmount,
      rows,
      (r) => r.billableAmount,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Metric(
          label: 'ВСЕГО РАСХОДОВ',
          value: totalAmounts.isEmpty
              ? ttFormatMoney(totals?.totalAmount ?? 0, '')
              : totalAmounts.join(' · '),
          prominent: true,
        ),
        if (billableAmounts.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'К возмещению: ${billableAmounts.join(' · ')}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

class _UninvoicedKpi extends StatelessWidget {
  const _UninvoicedKpi({required this.totals, required this.rows});

  final TtReportTotals? totals;
  final List<TtReportRow> rows;

  @override
  Widget build(BuildContext context) {
    final hours =
        totals?.uninvoicedHours ??
        rows.fold<double>(0, (s, r) => s + r.uninvoicedHours);
    final amounts = _currencyAmounts(
      totals?.byCurrency,
      (b) => b.uninvoicedAmount + b.uninvoicedExpenses,
      rows,
      (r) => r.uninvoicedAmount + r.uninvoicedExpenses,
    );
    return Row(
      children: [
        Expanded(
          child: _Metric(
            label: 'НЕ ВЫСТАВЛЕНО ЧАСОВ',
            value: ttFormatHours(hours),
            prominent: true,
          ),
        ),
        Expanded(
          child: _Metric(
            label: 'СУММА',
            value: amounts.isEmpty ? '—' : amounts.join(' · '),
            accent: Theme.of(context).colorScheme.primary,
            alignEnd: true,
          ),
        ),
      ],
    );
  }
}

class _BudgetKpi extends StatelessWidget {
  const _BudgetKpi({required this.totals, required this.rows});

  final TtReportTotals? totals;
  final List<TtReportRow> rows;

  @override
  Widget build(BuildContext context) {
    final hoursBudget = rows.fold<double>(0, (s, r) => s + r.budgetHoursBudget);
    final hoursSpent = rows.fold<double>(0, (s, r) => s + r.budgetHoursSpent);
    final moneyBudgets = _currencyAmounts(
      totals?.byCurrency,
      (b) => b.budget,
      rows,
      (r) => r.budgetMoneyBudget,
    );
    final moneySpent = _currencyAmounts(
      totals?.byCurrency,
      (b) => b.spent,
      rows,
      (r) => r.budgetMoneySpent,
    );
    final overCount = rows.where((r) {
      if (r.budgetHoursBudget > 0 && r.budgetHoursSpent > r.budgetHoursBudget) {
        return true;
      }
      if (r.budgetMoneyBudget > 0 && r.budgetMoneySpent > r.budgetMoneyBudget) {
        return true;
      }
      return false;
    }).length;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _Metric(
                label: 'ПРОЕКТОВ',
                value: '${rows.length}',
                prominent: true,
              ),
            ),
            if (hoursBudget > 0)
              Expanded(
                child: _Metric(
                  label: 'ЧАСЫ',
                  value:
                      '${ttFormatHours(hoursSpent)} / ${ttFormatHours(hoursBudget)}',
                  alignEnd: true,
                ),
              ),
          ],
        ),
        if (moneyBudgets.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Бюджет: ${moneySpent.isEmpty ? '0' : moneySpent.join(' · ')} из ${moneyBudgets.join(' · ')}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
        if (overCount > 0) ...[
          const SizedBox(height: 4),
          Text(
            'Превышен бюджет: $overCount',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    this.prominent = false,
    this.accent,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool prominent;
  final Color? accent;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          style:
              (prominent
                      ? theme.textTheme.titleMedium
                      : theme.textTheme.titleSmall)
                  ?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent ?? scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
        ),
      ],
    );
  }
}

class _CurrencyWrap extends StatelessWidget {
  const _CurrencyWrap({required this.amounts});

  final List<String> amounts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Text(
        amounts.join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.end,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

List<String> _currencyAmounts(
  List<TtReportCurrencyBucket>? buckets,
  double Function(TtReportCurrencyBucket) bucketPick,
  List<TtReportRow> rows,
  double Function(TtReportRow) rowPick,
) {
  final map = <String, double>{};
  if (buckets != null && buckets.isNotEmpty) {
    for (final b in buckets) {
      final v = bucketPick(b);
      if (v != 0) map[b.currency] = (map[b.currency] ?? 0) + v;
    }
  } else {
    for (final r in rows) {
      final v = rowPick(r);
      if (v != 0) map[r.currency] = (map[r.currency] ?? 0) + v;
    }
  }
  return [for (final e in map.entries) ttFormatMoney(e.value, e.key)];
}
