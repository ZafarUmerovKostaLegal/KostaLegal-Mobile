import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_invoice_stats_cubit.dart';
import '../tt_report_ui.dart';

class TtInvoiceStatsView extends StatelessWidget {
  const TtInvoiceStatsView({
    super.key,
    required this.cubit,
    required this.sections,
  });

  final TtInvoiceStatsCubit cubit;
  final Widget sections;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TtInvoiceStatsCubit, TtInvoiceStatsState>(
        bloc: cubit,
        builder: (context, state) => RefreshIndicator.adaptive(
          onRefresh: cubit.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              ttReportGutter,
              4,
              ttReportGutter,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppSegmentedControl<TtStatsSource>(
                      segments: [
                        for (final source in TtStatsSource.values)
                          ButtonSegment(
                            value: source,
                            label: Text(source.label),
                          ),
                      ],
                      selected: {state.source},
                      onSelectionChanged: (picked) =>
                          cubit.load(source: picked.single),
                    ),
                  ),
                  const SizedBox(width: 8),
                  sections,
                ],
              ),
              const SizedBox(height: 10),
              AppHint('${state.source.hint}. Валюты не пересчитываются.'),
              const SizedBox(height: 12),
              ..._content(state),
            ],
          ),
        ),
      );

  List<Widget> _content(TtInvoiceStatsState state) {
    if (state.loading) return const [TtLoadingBlock()];
    if (state.error case final error?) {
      return [TtReportFailure(text: error, onRetry: cubit.load)];
    }
    final selected = state.selected;
    if (selected == null) {
      return const [
        AppEmptyState(
          icon: Icons.donut_large_rounded,
          title: 'Данных для статистики нет',
        ),
      ];
    }
    return [
      for (final stats in state.stats)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _CurrencyCard(
            stats: stats,
            selected: stats.currency == selected.currency,
            onTap: () => cubit.selectCurrency(stats.currency),
          ),
        ),
      const SizedBox(height: 8),
      _Partners(stats: selected),
    ];
  }
}

class _CurrencyCard extends StatelessWidget {
  const _CurrencyCard({
    required this.stats,
    required this.selected,
    required this.onTap,
  });

  final TtCurrencyStats stats;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.08)
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.4 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Text(
                  stats.currency,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      ttFormatMoney(stats.invoiced, ''),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Partners extends StatelessWidget {
  const _Partners({required this.stats});

  final TtCurrencyStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = stats.partnersTotal;
    final top = stats.partners.isEmpty ? 0.0 : stats.partners.first.amount;
    return TtReportSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Выставлено по партнёрам, ${stats.currency}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          if (stats.partners.isEmpty)
            const AppHint('В счетах этой валюты партнёр не указан'),
          for (final p in stats.partners)
            _PartnerBar(
              partner: p.partner,
              amount: ttFormatMoney(p.amount, ''),
              share: total <= 0 ? 0 : p.amount / total,
              length: top <= 0 ? 0 : p.amount / top,
            ),
        ],
      ),
    );
  }
}

class _PartnerBar extends StatelessWidget {
  const _PartnerBar({
    required this.partner,
    required this.amount,
    required this.share,
    required this.length,
  });

  final String partner;
  final String amount;
  final double share;
  final double length;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = share * 100;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  partner,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                amount,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              SizedBox(
                width: 52,
                child: Text(
                  percent > 0 && percent < 1
                      ? '<1%'
                      : '${percent.toStringAsFixed(0)}%',
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: length.clamp(0, 1),
              minHeight: 7,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }
}
