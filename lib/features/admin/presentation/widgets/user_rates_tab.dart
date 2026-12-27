import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/user_card_cubit.dart';
import 'rate_change_form.dart';
import 'rate_form.dart';

enum _RateAction { edit, change, delete }

class UserRatesTab extends StatelessWidget {
  const UserRatesTab({super.key});

  String _scope(UserCardState state, UserRate rate) {
    final project = rate.projectId;
    if (project == null) return 'Общая, на все проекты';
    return state.projects.loaded || !state.projects.loading
        ? state.projects.labelOf(project)
        : 'Проект';
  }

  Future<void> _edit(
    BuildContext context,
    RateKind kind, [
    UserRate? rate,
  ]) async {
    final cubit = context.read<UserCardCubit>();
    final saved = await showAppSheet<bool>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: RateForm(kind: kind, editing: rate),
      ),
    );
    if (saved == true && context.mounted) {
      context.showAppMessage(
        rate == null ? 'Ставка добавлена' : 'Ставка сохранена',
      );
    }
  }

  Future<void> _open(BuildContext context, UserRate rate) async {
    final cubit = context.read<UserCardCubit>();
    final scope = _scope(cubit.state, rate);
    final action = await showAppActionSheet<_RateAction>(
      context: context,
      icon: Icons.payments_outlined,
      caption: rate.kind.label,
      title: '${formatMoney(rate.amount, rate.currency)} в час',
      subtitle: '$scope\n${ratePeriod(rate)}',
      actions: const [
        AppSheetActionItem(
          value: _RateAction.change,
          icon: Icons.event_repeat_rounded,
          label: 'Сменить с даты',
          hint: 'Прежняя ставка останется до этого дня',
        ),
        AppSheetActionItem(
          value: _RateAction.edit,
          icon: Icons.edit_outlined,
          label: 'Изменить',
        ),
        AppSheetActionItem(
          value: _RateAction.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          danger: true,
          separated: true,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case _RateAction.edit:
        await _edit(context, rate.kind, rate);
      case _RateAction.change:
        final saved = await showAppSheet<bool>(
          context: context,
          builder: (_) => BlocProvider.value(
            value: cubit,
            child: RateChangeForm(rate: rate, scope: scope),
          ),
        );
        if (saved == true && context.mounted) {
          context.showAppMessage('Ставка изменена');
        }
      case _RateAction.delete:
        final confirmed = await showAppConfirmSheet(
          context: context,
          title: 'Удалить ставку?',
          message:
              '${formatMoney(rate.amount, rate.currency)} в час, '
              '${ratePeriod(rate).toLowerCase()}. $scope.',
          confirmLabel: 'Удалить',
          icon: Icons.delete_outline_rounded,
          danger: true,
        );
        if (!confirmed) return;
        final error = await cubit.deleteRate(rate);
        if (context.mounted) {
          context.showAppMessage(error ?? 'Ставка удалена');
        }
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<UserCardCubit, UserCardState>(
        builder: (context, state) {
          final cubit = context.read<UserCardCubit>();
          final section = state.rates;
          final gutter = PageInsets.gutterOf(context);
          final empty = section.rates.isEmpty;
          return Column(
            children: [
              ProgressSlot(active: section.loading && !empty),
              Expanded(
                child: RefreshIndicator.adaptive(
                  onRefresh: cubit.loadRates,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      2,
                      gutter,
                      24 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      if (section.error != null)
                        AppErrorBanner(
                          section.error!,
                          onRetry: cubit.loadRates,
                        ),
                      if (section.loading && empty)
                        const Padding(
                          padding: EdgeInsets.only(top: 72),
                          child: Center(child: AppSpinner()),
                        )
                      else if (section.error == null || !empty) ...[
                        ..._section(context, state, RateKind.billable),
                        const SizedBox(height: 14),
                        ..._section(context, state, RateKind.cost),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );

  List<Widget> _section(
    BuildContext context,
    UserCardState state,
    RateKind kind,
  ) {
    final cubit = context.read<UserCardCubit>();
    final hidden = kind == RateKind.cost && state.rates.costHidden;
    final editable = cubit.access.canManageRates(kind) && !hidden;
    final today = toIsoDay(cubit.today);
    final rates = sortRates(state.rates.of(kind), state.projects.labelOf);
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              kind.label,
              style: adminTitleStyle(context).copyWith(fontSize: 15),
            ),
          ),
          if (editable)
            TextButton.icon(
              onPressed: () => _edit(context, kind),
              style: adminLinkStyle,
              icon: const AppIcon(Icons.add_rounded, size: 19),
              label: const Text('Добавить'),
            ),
        ],
      ),
      const SizedBox(height: 6),
      if (hidden)
        const AppHint('Себестоимость видят только администраторы и партнёры.')
      else if (rates.isEmpty)
        AppHint(
          kind == RateKind.billable
              ? 'Ставок нет. Без оплачиваемой ставки сотрудника нельзя '
                    'подключить к проекту в этой валюте.'
              : 'Ставок нет.',
        ),
      if (!hidden)
        for (final rate in rates) ...[
          _RateTile(
            rate: rate,
            scope: _scope(state, rate),
            current: rateIsCurrent(rate, today),
            onTap: editable ? () => _open(context, rate) : null,
          ),
          const SizedBox(height: 8),
        ],
    ];
  }
}

class _RateTile extends StatelessWidget {
  const _RateTile({
    required this.rate,
    required this.scope,
    required this.current,
    required this.onTap,
  });

  final UserRate rate;
  final String scope;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AdminCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                formatMoney(rate.amount, rate.currency),
                style: adminTitleStyle(context).copyWith(fontSize: 16),
              ),
            ),
            if (current) ...[
              const SizedBox(width: 8),
              const AppTag(label: 'Действует', color: adminSuccess),
            ],
          ],
        ),
        const SizedBox(height: 3),
        Text(
          scope,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: adminNoteStyle(
            context,
          ).copyWith(color: Theme.of(context).colorScheme.onSurface),
        ),
        Text(ratePeriod(rate), style: adminNoteStyle(context)),
      ],
    ),
  );
}
