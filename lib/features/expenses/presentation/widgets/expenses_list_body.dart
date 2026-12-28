import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_permissions.dart';
import '../bloc/expenses_state.dart';
import '../expense_ui.dart';
import 'expense_cash_view.dart';
import 'expense_section_bar.dart';

class ExpensesListBody extends StatelessWidget {
  const ExpensesListBody({
    super.key,
    required this.state,
    required this.onRefresh,
    required this.onFilterChanged,
    required this.onOpen,
    this.onSection,
    this.onFiltersChanged,
    this.onOpenFilters,
    this.search,
    this.onSearchChanged,
    this.onOpenReport,
    this.onLoadMore,
  });

  final ExpensesState state;
  final Future<void> Function() onRefresh;

  final ValueChanged<String?> onFilterChanged;
  final ValueChanged<String> onOpen;
  final ValueChanged<ExpenseSection>? onSection;

  final ValueChanged<ExpenseFilters>? onFiltersChanged;
  final VoidCallback? onOpenFilters;
  final TextEditingController? search;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onOpenReport;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = state is ExpensesReady ? state as ExpensesReady : null;
    final section = ready?.section ?? ExpenseSection.company;
    final initialLoading = state is ExpensesInitial || state is ExpensesLoading;
    final refreshing = ready?.refreshing ?? false;
    final filters = ready?.filters ?? const ExpenseFilters();
    final sections = ready?.sections ?? const [ExpenseSection.company];

    final children = <Widget>[
      if (sections.length > 1) ...[
        PageBleed(
          child: ExpenseSectionBar(
            sections: sections,
            selected: section,
            approvalsCount: ready?.approvalsCount,
            enabled: ready != null && onSection != null,
            onSelected: (s) => onSection?.call(s),
          ),
        ),
        const SizedBox(height: 16),
      ],
      Row(
        children: [
          Expanded(
            child: Text(
              section.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (onOpenReport != null)
            TextButton.icon(
              onPressed: onOpenReport,
              icon: const AppIcon(Icons.insert_chart_outlined_rounded),
              label: const Text('Отчёт'),
            ),
        ],
      ),
      const SizedBox(height: 2),
      _Summary(ready: ready, loading: initialLoading || refreshing),
      const SizedBox(height: 12),
      _SearchRow(
        controller: search,
        onChanged: onSearchChanged,
        hint: section == ExpenseSection.cash
            ? 'Поиск по записям кассы'
            : 'Описание, номер заявки или автор',
        activeFilters: section.isList ? filters.activeCount : null,
        onOpenFilters: section.isList ? onOpenFilters : null,
      ),
      if (section.isList && filters.activeCount > 0) ...[
        const SizedBox(height: 10),
        _ActiveFilters(filters: filters, onChanged: onFiltersChanged),
      ],
      if (section.hasStatusFilter) ...[
        const SizedBox(height: 10),
        PageBleed(
          child: SizedBox(
            height: 38,
            child: ListView.separated(
              padding: PageInsets.horizontal(context),
              scrollDirection: Axis.horizontal,
              itemCount: expenseStatusFilters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final (status, label) = expenseStatusFilters[i];
                final count = ready?.counts[status] ?? 0;
                return ChoiceChip(
                  label: Text(
                    count == 0 ? label : '$label ${count > 99 ? '99+' : count}',
                  ),
                  selected: ready?.statusFilter == status,
                  visualDensity: VisualDensity.compact,
                  onSelected: ready == null || refreshing
                      ? null
                      : (_) => onFilterChanged(status),
                );
              },
            ),
          ),
        ),
      ],
      const SizedBox(height: 12),
      if (refreshing && !initialLoading)
        const LinearProgressIndicator(minHeight: 2)
      else
        const SizedBox(height: 2),
      const SizedBox(height: 8),
      if (section == ExpenseSection.cash && ready != null)
        ExpenseCashView(
          ledger: ready.cash,
          error: ready.cashError,
          searching: refreshing,
        )
      else if (initialLoading || (refreshing && (ready?.items.isEmpty ?? true)))
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: AppSpinner()),
        )
      else if (state case ExpensesFailure(:final message))
        _EmptyPane(
          icon: Icons.error_outline,
          title: 'Не удалось загрузить',
          description: message,
        )
      else if (ready != null && ready.items.isEmpty)
        _EmptyPane(
          icon: section == ExpenseSection.approvals
              ? Icons.task_alt_rounded
              : Icons.receipt_long_outlined,
          title: section == ExpenseSection.approvals
              ? 'Все заявки рассмотрены'
              : 'Ничего не найдено',
          description:
              filters.activeCount > 0 ||
                  filters.search.isNotEmpty ||
                  ready.statusFilter != null
              ? 'Измените поиск или фильтры.'
              : 'Здесь пока нет расходов.',
        )
      else if (ready != null)
        for (final expense in ready.items)
          _ExpenseListTile(
            expense: expense,
            section: section,
            onTap: () => onOpen(expense.id),
          ),
      if (ready != null && ready.hasMore && !initialLoading)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Center(
            child: ready.loadingMore
                ? const AppSpinner()
                : OutlinedButton(
                    onPressed: refreshing ? null : onLoadMore,
                    child: const Text('Показать ещё'),
                  ),
          ),
        ),
    ];

    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: ResponsivePageBody(
        edgeToEdge: true,
        child: Builder(
          builder: (context) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(
              bottom: PageInsets.bottomOf(context, fab: true),
            ),
            children: withPageGutter(children),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.ready, required this.loading});

  final ExpensesReady? ready;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = ready;
    String text;
    if (r == null) {
      text = 'Загрузка…';
    } else if (r.section == ExpenseSection.cash) {
      text = 'Остаток и движения наличных';
    } else {
      final count = r.total ?? r.items.length;
      text = _plural(count, 'заявка', 'заявки', 'заявок');
      if (r.totalAmountUzs != null && count > 0) {
        text += ' · ${formatMoney(r.totalAmountUzs!, currency: 'UZS')}';
      }
      if (loading) text = 'Обновление… · $text';
    }
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

String _plural(int n, String one, String few, String many) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  final word = mod10 == 1 && mod100 != 11
      ? one
      : (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14) ? few : many);
  return '$n $word';
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.onChanged,
    required this.hint,
    required this.activeFilters,
    required this.onOpenFilters,
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String hint;
  final int? activeFilters;
  final VoidCallback? onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final field = TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: scheme.surface,
        prefixIcon: const AppIcon(Icons.search_rounded, size: 21),
        suffixIcon: controller == null
            ? null
            : ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller!,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Очистить',
                        icon: const AppIcon(Icons.close_rounded, size: 19),
                        onPressed: () {
                          controller!.clear();
                          onChanged?.call('');
                        },
                      ),
              ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
    if (activeFilters == null) return field;
    final count = activeFilters!;
    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: 8),
        Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          child: IconButton.outlined(
            tooltip: 'Фильтры',
            onPressed: onOpenFilters,
            style: IconButton.styleFrom(
              minimumSize: const Size(46, 46),
              side: BorderSide(
                color: count > 0 ? scheme.primary : scheme.outlineVariant,
              ),
              backgroundColor: count > 0
                  ? scheme.primary.withValues(alpha: 0.08)
                  : scheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: AppIcon(
              Icons.tune_rounded,
              color: count > 0 ? scheme.primary : scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActiveFilters extends StatelessWidget {
  const _ActiveFilters({required this.filters, required this.onChanged});

  final ExpenseFilters filters;
  final ValueChanged<ExpenseFilters>? onChanged;

  @override
  Widget build(BuildContext context) {
    final f = filters;
    final chips = <(String, ExpenseFilters)>[
      if (f.dates case (final from, final to))
        (
          '${formatExpenseDate(from)} – ${formatExpenseDate(to)}',
          f.copyWith(dates: () => null),
        )
      else if (f.period != ExpensePeriod.all)
        (f.period.label, f.copyWith(period: ExpensePeriod.all)),
      if (f.author case final author?)
        ('Автор: ${author.name}', f.copyWith(author: () => null)),
      if (f.partner case final partner?)
        (partner.name, f.copyWith(partner: () => null)),
      if (f.sort != ExpenseSort.createdAt)
        (f.sort.label, f.copyWith(sort: ExpenseSort.createdAt)),
      if (f.type != null)
        (
          ExpenseCatalog.typeLabel(f.type) ?? f.type!,
          f.copyWith(clearType: true),
        ),
      if (f.category != null)
        (
          ExpenseCatalog.categoryLabel(f.category) ?? f.category!,
          f.copyWith(clearCategory: true),
        ),
      if (f.reimbursable != null)
        (
          f.reimbursable! ? 'Возмещаемые' : 'Невозмещаемые',
          f.copyWith(clearReimbursable: true),
        ),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (label, without) in chips)
          InputChip(
            label: Text(label),
            visualDensity: VisualDensity.compact,
            onDeleted: onChanged == null ? null : () => onChanged!(without),
            deleteButtonTooltipMessage: 'Убрать',
          ),
        if (chips.length > 1 && onChanged != null)
          ActionChip(
            label: const Text('Сбросить все'),
            visualDensity: VisualDensity.compact,
            onPressed: () => onChanged!(ExpenseFilters(search: f.search)),
          ),
      ],
    );
  }
}

class _ExpenseListTile extends StatelessWidget {
  const _ExpenseListTile({
    required this.expense,
    required this.section,
    required this.onTap,
  });

  final Expense expense;
  final ExpenseSection section;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = expenseStatusColor(expense.status);
    final kind = section == ExpenseSection.partners
        ? ExpenseCatalog.categoryLabel(expense.expenseSubtype)
        : section == ExpenseSection.clients
        ? null
        : ExpenseCatalog.typeLabel(expense.expenseType);
    final payment = ExpenseCatalog.paymentLabel(expense.paymentMethod);
    final meta = [
      expense.authorName?.trim(),
      expense.projectName?.trim(),
      formatExpenseDate(expense.date),
    ].whereType<String>().where((s) => s.isNotEmpty && s != '—').join(' · ');

    final status = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        expenseStatusText(expense),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
    final tags = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        status,
        if (kind != null) _Tag(text: kind),
        if (payment != null)
          Tooltip(
            message: payment,
            child: AppIcon(
              expensePaymentIcon(expense.paymentMethod),
              size: 17,
              color: scheme.onSurfaceVariant,
            ),
          ),
        if (!expense.isReimbursable) const _Tag(text: 'Невозмещаемый'),
      ],
    );

    final radius = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ColoredBox(color: color, child: const SizedBox(width: 4)),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  expense.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                                if (meta.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    meta,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                tags,
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                expense.formattedAmount,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 18),
                              AppIcon(
                                Icons.chevron_right_rounded,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
      ),
    );
  }
}

class _EmptyPane extends StatelessWidget {
  const _EmptyPane({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          AppIcon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            description,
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
