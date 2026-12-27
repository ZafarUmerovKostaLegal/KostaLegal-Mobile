import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_report_logic.dart';
import '../../domain/tt_report_period.dart';
import '../tt_report_ui.dart';

class TtReportRowCard extends StatefulWidget {
  const TtReportRowCard({
    super.key,
    required this.type,
    required this.row,
    this.people = const TtPeople({}),
    this.badge = TtRowBadge.none,
    this.stage = TtReviewStage.none,
    this.onOpen,
    this.onPerson,
    this.onSubmitForReview,
    this.submitting = false,
  });

  final TtReportType type;
  final TtReportRow row;
  final TtPeople people;
  final TtRowBadge badge;
  final TtReviewStage stage;
  final VoidCallback? onOpen;
  final ValueChanged<TtReportUserBreakdown>? onPerson;
  final VoidCallback? onSubmitForReview;
  final bool submitting;

  @override
  State<TtReportRowCard> createState() => _TtReportRowCardState();
}

class _TtReportRowCardState extends State<TtReportRowCard> {
  bool _expanded = false;

  void _toggle() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasUsers = row.users.isNotEmpty;
    final canSubmit =
        widget.onSubmitForReview != null && widget.stage == TtReviewStage.none;
    final tags = <Widget>[
      if (widget.badge == TtRowBadge.invoiced)
        const AppTag(label: 'В счёте', color: ttReportBlue)
      else if (widget.badge == TtRowBadge.confirmed ||
          widget.stage == TtReviewStage.confirmed)
        const AppTag(label: 'Подтверждён', color: ttReportGreen)
      else if (widget.stage != TtReviewStage.none)
        AppTag(
          label: ttReviewStageLabel(widget.stage),
          color: ttStageColor(widget.stage),
        ),
    ];

    return TtReportSurface(
      padding: EdgeInsets.zero,
      onTap: widget.onOpen ?? (hasUsers ? _toggle : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                          if (row.subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              row.subtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _TrailingSummary(type: widget.type, row: row),
                  ],
                ),
                const SizedBox(height: 9),
                _RowDetails(type: widget.type, row: row),
                if (tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: tags),
                ],
              ],
            ),
          ),
          if (hasUsers || canSubmit)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
              child: Wrap(
                alignment: hasUsers
                    ? WrapAlignment.spaceBetween
                    : WrapAlignment.end,
                children: [
                  if (hasUsers)
                    TextButton.icon(
                      onPressed: _toggle,
                      iconAlignment: IconAlignment.end,
                      style: _compact(scheme.onSurfaceVariant),
                      icon: AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: const AppIcon(
                          Icons.expand_more_rounded,
                          size: 18,
                        ),
                      ),
                      label: Text(
                        ttPlural(
                          row.users.length,
                          'сотрудник',
                          'сотрудника',
                          'сотрудников',
                        ),
                      ),
                    ),
                  if (canSubmit)
                    TextButton.icon(
                      onPressed: widget.submitting
                          ? null
                          : widget.onSubmitForReview,
                      style: _compact(scheme.primary),
                      icon: widget.submitting
                          ? const SizedBox.square(
                              dimension: 14,
                              child: AppSpinner(strokeWidth: 2),
                            )
                          : const AppIcon(Icons.send_outlined, size: 16),
                      label: const Text('На согласование'),
                    ),
                ],
              ),
            )
          else
            const SizedBox(height: 4),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded && hasUsers
                ? Column(
                    children: [
                      Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                      for (final u in row.users) _person(u, scheme, theme),
                      const SizedBox(height: 4),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  ButtonStyle _compact(Color color) => TextButton.styleFrom(
    foregroundColor: color,
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
    ),
  );

  Widget _person(TtReportUserBreakdown u, ColorScheme scheme, ThemeData theme) {
    final open = widget.onPerson;
    final hasLog = u.entries.isNotEmpty || u.projects.isNotEmpty;
    return InkWell(
      onTap: open == null || !hasLog ? null : () => open(u),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
        child: Row(
          children: [
            widget.people.avatar(u.userId, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                u.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatUserStat(u),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            SizedBox(
              width: 20,
              child: hasLog && open != null
                  ? AppIcon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: scheme.outline,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  String _formatUserStat(TtReportUserBreakdown u) {
    final parts = <String>[];
    if (widget.type != TtReportType.expenses && u.hours > 0) {
      parts.add(ttFormatHours(u.hours));
    }
    final amt = widget.type == TtReportType.expenses
        ? (u.totalAmount > 0 ? u.totalAmount : u.amount)
        : u.amount;
    if (amt > 0) parts.add(ttFormatMoney(amt, u.currency));
    return parts.isEmpty ? '—' : parts.join(' · ');
  }
}

class _TrailingSummary extends StatelessWidget {
  const _TrailingSummary({required this.type, required this.row});

  final TtReportType type;
  final TtReportRow row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final primary = switch (type) {
      TtReportType.time => ttFormatHours(row.totalHours),
      TtReportType.expenses => ttFormatMoney(row.totalAmount, row.currency),
      TtReportType.uninvoiced => ttFormatHours(row.uninvoicedHours),
      TtReportType.projectBudget => _budgetPrimary(row),
    };
    final secondary = switch (type) {
      TtReportType.time =>
        row.billableAmount > 0
            ? ttFormatMoney(row.billableAmount, row.currency)
            : (row.totalAmount > 0
                  ? ttFormatMoney(row.totalAmount, row.currency)
                  : ''),
      TtReportType.expenses =>
        row.billableAmount > 0
            ? 'возм. ${ttFormatMoney(row.billableAmount, row.currency)}'
            : '',
      TtReportType.uninvoiced =>
        (row.uninvoicedAmount + row.uninvoicedExpenses) > 0
            ? ttFormatMoney(
                row.uninvoicedAmount + row.uninvoicedExpenses,
                row.currency,
              )
            : '',
      TtReportType.projectBudget => row.budgetIsMonthly ? 'ежемес.' : '',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          primary,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (secondary.isNotEmpty)
          Text(
            secondary,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
  }

  String _budgetPrimary(TtReportRow r) {
    if (r.budgetHoursBudget > 0) {
      return '${(r.budgetHoursSpent / r.budgetHoursBudget * 100).round()}%';
    }
    if (r.budgetMoneyBudget > 0) {
      return '${(r.budgetMoneySpent / r.budgetMoneyBudget * 100).round()}%';
    }
    if (r.progressPercent != null) return '${r.progressPercent!.round()}%';
    return 'Без бюджета';
  }
}

class _RowDetails extends StatelessWidget {
  const _RowDetails({required this.type, required this.row});

  final TtReportType type;
  final TtReportRow row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    switch (type) {
      case TtReportType.time:
        final ratio = row.totalHours > 0
            ? (row.billableHours / row.totalHours).clamp(0.0, 1.0)
            : 0.0;
        final pct = (ratio * 100).round();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 4,
                backgroundColor: scheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(scheme.primary),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Оплачиваемые: ${ttFormatHours(row.billableHours)} ($pct%)',
              style: style,
            ),
          ],
        );
      case TtReportType.expenses:
        return Text(
          row.users.isEmpty
              ? 'Всего: ${ttFormatMoney(row.totalAmount, row.currency)}'
              : 'Участников: ${row.users.length}',
          style: style,
        );
      case TtReportType.uninvoiced:
        final parts = <String>[
          if (row.uninvoicedAmount > 0)
            'Время: ${ttFormatMoney(row.uninvoicedAmount, row.currency)}',
          if (row.uninvoicedExpenses > 0)
            'Расходы: ${ttFormatMoney(row.uninvoicedExpenses, row.currency)}',
        ];
        return Text(
          parts.isEmpty ? 'Нет невыставленных сумм' : parts.join(' · '),
          style: style,
        );
      case TtReportType.projectBudget:
        final hasHours = row.budgetHoursBudget > 0;
        final hasMoney = row.budgetMoneyBudget > 0;
        if (!hasHours && !hasMoney) {
          return Text('Лимит бюджета не задан', style: style);
        }
        final ratio = hasHours
            ? row.budgetHoursSpent / row.budgetHoursBudget
            : row.budgetMoneySpent / row.budgetMoneyBudget;
        final over = ratio > 1.0;
        final desc = hasHours
            ? '${ttFormatHours(row.budgetHoursSpent)} из ${ttFormatHours(row.budgetHoursBudget)} · ост. ${ttFormatHours(row.budgetHoursBudget - row.budgetHoursSpent)}'
            : '${ttFormatMoney(row.budgetMoneySpent, row.currency)} из ${ttFormatMoney(row.budgetMoneyBudget, row.currency)} · ост. ${ttFormatMoney(row.budgetMoneyBudget - row.budgetMoneySpent, row.currency)}';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio.clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: scheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(
                  over ? scheme.error : scheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              desc,
              style: style?.copyWith(color: over ? scheme.error : null),
            ),
          ],
        );
    }
  }
}
