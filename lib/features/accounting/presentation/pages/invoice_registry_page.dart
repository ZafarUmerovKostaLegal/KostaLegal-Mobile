import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_chip_strip.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../domain/invoice_registry.dart';
import '../accounting_ui.dart';
import '../bloc/invoice_registry_cubit.dart';
import '../widgets/registry_filter_sheets.dart';
import '../widgets/registry_row_card.dart';

typedef RegistryRowTap =
    void Function(String year, RegistryRow row, List<RegistryColumn> columns);

class InvoiceRegistryPage extends StatefulWidget {
  const InvoiceRegistryPage({
    super.key,
    this.sections,
    this.onRowTap,
    this.onAddRow,
  });

  final Widget? sections;
  final RegistryRowTap? onRowTap;
  final VoidCallback? onAddRow;

  @override
  State<InvoiceRegistryPage> createState() => _InvoiceRegistryPageState();
}

class _InvoiceRegistryPageState extends State<InvoiceRegistryPage> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<InvoiceRegistryCubit>();
    _search = TextEditingController(text: cubit.state.filter.search);
    cubit.start();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<InvoiceRegistryCubit, InvoiceRegistryState>(
      listenWhen: (a, b) => a.year != b.year,
      listener: (context, state) {
        if (_search.text != state.filter.search) {
          _search.text = state.filter.search;
        }
      },
      builder: (context, state) {
        final cubit = context.read<InvoiceRegistryCubit>();
        final visible = state.visible;
        final search = AppSearchField(
          controller: _search,
          hint: 'Поиск по реестру',
          onChanged: cubit.search,
        );
        final sections = widget.sections;
        final body = ResponsivePageBody(
          edgeToEdge: true,
          top: 8,
          child: RefreshIndicator.adaptive(
            onRefresh: cubit.refresh,
            child: Builder(
              builder: (context) => CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _Toolbar(
                      state: state,
                      top: sections == null
                          ? null
                          : AppToolbarRow(search: search, actions: [sections]),
                      onAddRow: state.year == registryManualYear
                          ? widget.onAddRow
                          : null,
                    ),
                  ),
                  SliverPadding(
                    padding: PageInsets.list(context),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        if (state.load == RegistryLoad.loading)
                          const SliverToBoxAdapter(child: _Skeleton())
                        else if (state.load == RegistryLoad.failure)
                          SliverToBoxAdapter(
                            child: AccountingMessage(
                              icon: Icons.cloud_off_rounded,
                              title: 'Реестр не загрузился',
                              text: state.error,
                              action: FilledButton.tonal(
                                onPressed: () => cubit.selectYear(state.year),
                                child: const Text('Повторить'),
                              ),
                            ),
                          )
                        else if (visible.isEmpty)
                          SliverToBoxAdapter(
                            child: AccountingMessage(
                              icon: Icons.manage_search_rounded,
                              title: state.rows.isEmpty
                                  ? 'На этом листе пока нет строк'
                                  : 'Ничего не найдено',
                              text: state.rows.isEmpty
                                  ? null
                                  : 'Измените поиск или сбросьте фильтры',
                              action: state.rows.isEmpty
                                  ? null
                                  : OutlinedButton(
                                      onPressed: () {
                                        _search.clear();
                                        cubit.setFilter(const RegistryFilter());
                                      },
                                      child: const Text('Сбросить всё'),
                                    ),
                            ),
                          )
                        else
                          SliverList.separated(
                            itemCount: visible.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) => RegistryRowCard(
                              year: state.year,
                              row: visible[i],
                              onTap: () {
                                final row = visible[i];
                                if (widget.onRowTap case final open?) {
                                  open(state.year, row, state.columns);
                                  return;
                                }
                                showRegistryRowSheet<void>(
                                  context,
                                  year: state.year,
                                  row: row,
                                  columns: state.columns,
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return sections == null
            ? AppToolbarScaffold(
                toolbar: AppToolbarRow(search: search),
                body: body,
              )
            : body;
      },
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.state,
    required this.top,
    required this.onAddRow,
  });

  final InvoiceRegistryState state;
  final Widget? top;
  final VoidCallback? onAddRow;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<InvoiceRegistryCubit>();
    final theme = Theme.of(context);
    final f = state.filter;
    final rows = state.rows;
    final ready = state.load == RegistryLoad.ready;
    final visible = ready ? state.visible : const <RegistryRow>[];
    final totals = registryTotalsByCurrency(visible);
    final hasAmounts = state.year != registryChecklistYear;

    Future<void> pickSet(
      String title,
      IconData icon,
      List<String> options,
      Set<String> selected,
      RegistryFilter Function(Set<String>) apply,
    ) async {
      final picked = await showRegistryMultiSelect(
        context,
        title: title,
        icon: icon,
        options: options,
        selected: selected,
      );
      if (picked != null) cubit.setFilter(apply(picked));
    }

    String chipLabel(String base, Set<String> values) => values.isEmpty
        ? base
        : values.length == 1
        ? values.first
        : '$base · ${values.length}';

    final periodActive =
        f.dateFrom != null ||
        f.dateTo != null ||
        f.months.isNotEmpty ||
        f.numberQuery.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: withPageGutter([
        if (top case final top?) ...[top, const SizedBox(height: 12)],
        PageBleed(
          child: AppChipStrip(
            key: const Key('registry-years'),
            children: [
              for (final id in state.yearIds)
                ChoiceChip(
                  label: Text(registryYearLabel(id)),
                  selected: id == state.year,
                  onSelected: (_) => cubit.selectYear(id),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        PageBleed(
          child: AppChipStrip(
            key: const Key('registry-filters'),
            children: [
              if (f.activeCount > 0)
                ActionChip(
                  avatar: const AppIcon(Icons.filter_alt_off_outlined),
                  label: const Text('Сбросить'),
                  onPressed: cubit.clearFilters,
                ),
              if (rows.any((r) => (r['partner'] ?? '').isNotEmpty))
                _DropChip(
                  label: chipLabel('Партнёр', f.partners),
                  selected: f.partners.isNotEmpty,
                  onTap: () => pickSet(
                    'Партнёр',
                    Icons.person_outline_rounded,
                    registryPartnerOptions(rows),
                    f.partners,
                    (v) => f.copyWith(partners: v),
                  ),
                ),
              _DropChip(
                label: chipLabel('Клиент', f.clients),
                selected: f.clients.isNotEmpty,
                onTap: () => pickSet(
                  'Клиент',
                  Icons.business_outlined,
                  registryClientOptions(rows),
                  f.clients,
                  (v) => f.copyWith(clients: v),
                ),
              ),
              if (hasAmounts)
                _DropChip(
                  label: chipLabel('Валюта', f.currencies),
                  selected: f.currencies.isNotEmpty,
                  onTap: () => pickSet(
                    'Валюта',
                    Icons.currency_exchange_rounded,
                    registryCurrencyOptions(rows),
                    f.currencies,
                    (v) => f.copyWith(currencies: v),
                  ),
                ),
              if (hasAmounts)
                _DropChip(
                  label: chipLabel('Статус', f.statuses),
                  selected: f.statuses.isNotEmpty,
                  onTap: () => pickSet(
                    'Статус',
                    Icons.flag_outlined,
                    registryStatusOptions(state.year, rows),
                    f.statuses,
                    (v) => f.copyWith(statuses: v),
                  ),
                ),
              _DropChip(
                label: 'Период и номер',
                selected: periodActive,
                onTap: () async {
                  final next = await showRegistryPeriodSheet(context, f);
                  if (next != null) cubit.setFilter(next);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (ready) ...[
          Text(
            '${registrySheetName(state.year)} · показано ${visible.length} из ${rows.length}'
            '${state.mode == RegistrySheetMode.system ? ' · инвойсы из системы' : ''}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (hasAmounts && totals.isNotEmpty) ...[
            const SizedBox(height: 8),
            _Totals(totals: totals),
          ],
          if (onAddRow != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onAddRow,
              icon: const AppIcon(Icons.add_rounded, size: 20),
              label: const Text('Добавить строку'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ]),
    );
  }
}

class _DropChip extends StatelessWidget {
  const _DropChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(label, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 2),
          const AppIcon(Icons.arrow_drop_down_rounded, size: 16),
        ],
      ),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.totals});

  final List<CurrencyTotal> totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      color: scheme.secondaryContainer.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Выставлено по валютам',
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSecondaryContainer,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 18,
              runSpacing: 6,
              children: [
                for (final t in totals)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatRegistryAmount(t.amount),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: ' ${t.currency}',
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Column(
      children: [
        for (var i = 0; i < 5; i++)
          Container(
            height: 112,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
      ],
    );
  }
}
