import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/corporate_card.dart';
import '../bloc/corporate_card_cubit.dart';
import '../expense_ui.dart';
import '../widgets/corporate_card_filters_sheet.dart';
import '../widgets/expense_record_tile.dart';

class CorporateCardPage extends StatefulWidget {
  const CorporateCardPage({super.key, this.onOpen});

  final ValueChanged<String>? onOpen;

  @override
  State<CorporateCardPage> createState() => _CorporateCardPageState();
}

class _CorporateCardPageState extends State<CorporateCardPage> {
  final _search = TextEditingController();

  CorporateCardCubit get _cubit => context.read<CorporateCardCubit>();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(String id) {
    final open = widget.onOpen;
    open == null ? context.push(AppRoutes.expenseDetailPath(id)) : open(id);
  }

  Future<void> _openFilters() async {
    final cubit = _cubit;
    final chosen = await showCorporateCardFilters(context, cubit.state.filters);
    if (chosen != null && mounted) cubit.setFilters(chosen);
  }

  void _reset() {
    _search.clear();
    _cubit.setFilters(const CorporateCardFilters());
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<CorporateCardCubit, CorporateCardState>(
        builder: (context, state) {
          final rows = state.visible;
          return ResponsivePageBody(
            edgeToEdge: true,
            top: 8,
            child: RefreshIndicator.adaptive(
              onRefresh: _cubit.load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(child: _toolbar(context, state)),
                  SliverPadding(
                    padding: PageInsets.list(context, top: 4),
                    sliver: _content(state, rows.length),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _toolbar(BuildContext context, CorporateCardState state) {
    final theme = Theme.of(context);
    final filters = state.filters;
    final error = state.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: withPageGutter([
        Row(
          children: [
            Expanded(
              child: AppSearchField(
                controller: _search,
                hint: 'Описание, владелец, комментарий',
                onChanged: (text) => _cubit.setFilters(
                  _cubit.state.filters.copyWith(search: text),
                ),
              ),
            ),
            const SizedBox(width: 8),
            AppToolButton(
              icon: Icons.tune_rounded,
              tooltip: 'Фильтры',
              badge: filters.activeCount,
              onPressed: _openFilters,
            ),
          ],
        ),
        const SizedBox(height: 10),
        PageBleed(
          child: SizedBox(
            height: 40,
            child: ListView(
              key: const Key('corporate-cards'),
              padding: PageInsets.horizontal(context),
              scrollDirection: Axis.horizontal,
              children: [
                for (final (id, owner) in [
                  (null, 'Все карты'),
                  for (final card in corporateCards) (card.id, card.owner),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(owner),
                      selected: filters.cardId == id,
                      onSelected: (_) =>
                          _cubit.setFilters(filters.copyWith(cardId: () => id)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (state.rows.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: 'Итого: ',
                    children: [
                      TextSpan(
                        text: formatMoney(
                          (state.totalUzs * 100).round() / 100,
                          currency: 'UZS',
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (state.loading)
                const SizedBox.square(
                  dimension: 16,
                  child: AppSpinner(strokeWidth: 2),
                )
              else
                Text(
                  'Операций: ${state.visible.length}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
        if (error != null && state.rows.isNotEmpty) ...[
          const SizedBox(height: 10),
          AppErrorBanner(error, onRetry: _cubit.load),
        ],
        const SizedBox(height: 8),
      ]),
    );
  }

  Widget _content(CorporateCardState state, int count) {
    final error = state.error;
    if (state.rows.isEmpty) {
      if (state.loading) {
        return const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 56),
            child: Center(child: AppSpinner()),
          ),
        );
      }
      if (error != null) {
        return SliverToBoxAdapter(
          child: AppEmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Не удалось загрузить операции',
            text: error,
            action: FilledButton.tonal(
              onPressed: _cubit.load,
              style: appButtonStyle,
              child: const Text('Повторить'),
            ),
          ),
        );
      }
    }
    if (count == 0) {
      final clean = state.filters.isDefault;
      return SliverToBoxAdapter(
        child: AppEmptyState(
          icon: Icons.credit_card_outlined,
          title: 'По этой карте операций пока нет',
          text: clean
              ? 'Здесь появятся расходы по карте, партнёров и компании'
              : 'Измените поиск или сбросьте фильтры',
          action: clean
              ? null
              : OutlinedButton(
                  onPressed: _reset,
                  style: appButtonStyle,
                  child: const Text('Сбросить'),
                ),
        ),
      );
    }
    return SliverList.separated(
      itemCount: count,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final e = state.visible[i];
        final kind = corporateCardKind(e);
        return ExpenseRecordTile(
          title: corporateCardDescription(e),
          owner: corporateCardOwner(e),
          meta: [
            formatExpenseDate(e.date),
            corporateCardPaymentLabel(e.paymentMethod),
          ].join(' · '),
          amount: formatMoney(e.amount, currency: 'UZS'),
          tag: kind.isEmpty ? null : kind,
          onTap: () => _open(e.id),
        );
      },
    );
  }
}
