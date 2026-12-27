import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/entities/expense_sections.dart';
import '../expense_ui.dart';

class ExpenseCashView extends StatefulWidget {
  const ExpenseCashView({
    super.key,
    required this.ledger,
    required this.error,
    required this.searching,
  });

  final CashLedger? ledger;
  final String? error;

  final bool searching;

  @override
  State<ExpenseCashView> createState() => _ExpenseCashViewState();
}

enum _CashFilter { all, expenses, topups }

class _ExpenseCashViewState extends State<ExpenseCashView> {
  _CashFilter _filter = _CashFilter.all;

  bool _matches(CashMovement m) => switch (_filter) {
    _CashFilter.all => true,
    _CashFilter.expenses => m.kind == CashKind.expense,
    _CashFilter.topups => m.kind != CashKind.expense,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ledger = widget.ledger;
    if (ledger == null) {
      if (widget.error != null) {
        return _Message(
          icon: Icons.error_outline,
          title: 'Касса недоступна',
          text: widget.error!,
        );
      }
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: AppSpinner()),
      );
    }

    final rows = ledger.history.where(_matches).toList();
    final byDay = <String, List<CashMovement>>{};
    for (final m in rows) {
      byDay.putIfAbsent(formatExpenseDate(m.createdAt), () => []).add(m);
    }
    final spent = ledger.history
        .where((m) => m.kind == CashKind.expense)
        .fold<double>(0, (sum, m) => sum + m.amount.abs());
    final added = ledger.history
        .where((m) => m.kind == CashKind.topup)
        .fold<double>(0, (sum, m) => sum + m.amount.abs());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Остаток в кассе',
                style: TextStyle(
                  color: scheme.onPrimary.withValues(alpha: 0.8),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ledger.balanceSet && ledger.balance != null
                    ? formatMoney(ledger.balance!, currency: 'UZS')
                    : 'Не задан',
                style: TextStyle(
                  color: scheme.onPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Stat(
                    label: 'Расходы',
                    value: formatMoney(spent),
                    color: scheme.onPrimary,
                  ),
                  const SizedBox(width: 24),
                  _Stat(
                    label: 'Пополнения',
                    value: formatMoney(added),
                    color: scheme.onPrimary,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppSegmentedControl<_CashFilter>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _CashFilter.all, label: Text('Все')),
            ButtonSegment(value: _CashFilter.expenses, label: Text('Расходы')),
            ButtonSegment(value: _CashFilter.topups, label: Text('Пополнения')),
          ],
          selected: {_filter},
          onSelectionChanged: (v) => setState(() => _filter = v.first),
        ),
        const SizedBox(height: 8),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(widget.error!, style: TextStyle(color: scheme.error)),
          ),
        if (rows.isEmpty)
          const _Message(
            icon: Icons.receipt_long_outlined,
            title: 'Записей нет',
            text: 'Измените поиск или фильтр.',
          )
        else
          for (final day in byDay.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
              child: Text(
                day.key,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  for (final (i, m) in day.value.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 60),
                    _CashRow(movement: m),
                  ],
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _CashRow extends StatelessWidget {
  const _CashRow({required this.movement});

  final CashMovement movement;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final m = movement;
    final (icon, color, sign) = switch (m.kind) {
      CashKind.expense => (
        Icons.north_east_rounded,
        const Color(0xFFDC2626),
        '−',
      ),
      CashKind.topup => (
        Icons.south_west_rounded,
        const Color(0xFF16A34A),
        '+',
      ),
      CashKind.set => (Icons.tune_rounded, scheme.primary, ''),
    };
    final time = m.createdAt == null
        ? ''
        : '${m.createdAt!.hour.toString().padLeft(2, '0')}:'
              '${m.createdAt!.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withValues(alpha: 0.12),
            child: AppIcon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  [m.kind.label, if (time.isNotEmpty) time].join(' · '),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sign${formatMoney(m.amount.abs())}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: m.kind == CashKind.set ? scheme.onSurface : color,
                ),
              ),
              Text(
                'остаток ${formatMoney(m.balanceAfter)}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: color.withValues(alpha: 0.75), fontSize: 12),
        ),
        Text(
          value,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          AppIcon(icon, size: 44, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
