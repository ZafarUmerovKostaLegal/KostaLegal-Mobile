import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_sheet.dart';

import '../../domain/entities/expense_sections.dart';

Future<ExpenseFilters?> showExpenseFiltersSheet(
  BuildContext context, {
  required ExpenseSection section,
  required ExpenseFilters filters,
  bool companyExpenses = false,
}) {
  return showAppSheet<ExpenseFilters>(
    context: context,
    builder: (_) => _FiltersSheet(
      section: section,
      initial: filters,
      companyExpenses: companyExpenses,
    ),
  );
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({
    required this.section,
    required this.initial,
    required this.companyExpenses,
  });

  final ExpenseSection section;
  final ExpenseFilters initial;
  final bool companyExpenses;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late ExpenseFilters _filters = widget.initial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final types = {
      for (final e in ExpenseCatalog.typesFor(widget.section).entries)
        if (widget.companyExpenses || e.key != 'company_expense')
          e.key: e.value,
    };
    final partners = widget.section == ExpenseSection.partners;

    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    Widget choices<T>({
      required Map<T?, String> options,
      required T? value,
      required ValueChanged<T?> onChanged,
    }) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Text(e.value),
            selected: value == e.key,
            onSelected: (_) => onChanged(e.key),
          ),
      ],
    );

    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.tune_rounded,
        caption: 'Расходы',
        title: 'Фильтры',
        subtitle: _filters.activeCount == 0
            ? 'Без фильтров'
            : 'Активно: ${_filters.activeCount}',
        trailing: TextButton(
          onPressed: _filters.activeCount == 0
              ? null
              : () => setState(
                  () => _filters = ExpenseFilters(search: _filters.search),
                ),
          child: const Text('Сбросить'),
        ),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title('Период'),
          choices<ExpensePeriod>(
            options: {for (final p in ExpensePeriod.values) p: p.label},
            value: _filters.period,
            onChanged: (p) => setState(
              () =>
                  _filters = _filters.copyWith(period: p ?? ExpensePeriod.all),
            ),
          ),
          if (types.isNotEmpty) ...[
            title('Тип расхода'),
            choices<String>(
              options: {null: 'Все', ...types},
              value: _filters.type,
              onChanged: (t) => setState(
                () =>
                    _filters = _filters.copyWith(type: t, clearType: t == null),
              ),
            ),
          ],
          if (partners) ...[
            title('Категория'),
            choices<String>(
              options: {null: 'Все', ...ExpenseCatalog.partnerCategories},
              value: _filters.category,
              onChanged: (c) => setState(
                () => _filters = _filters.copyWith(
                  category: c,
                  clearCategory: c == null,
                ),
              ),
            ),
          ],
          title('Возмещение'),
          AppSegmentedControl<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Все')),
              ButtonSegment(value: 1, label: Text('Возмещаемые')),
              ButtonSegment(value: 2, label: Text('Нет')),
            ],
            selected: {
              switch (_filters.reimbursable) {
                null => 0,
                true => 1,
                false => 2,
              },
            },
            onSelectionChanged: (v) => setState(
              () => _filters = _filters.copyWith(
                reimbursable: v.first == 1,
                clearReimbursable: v.first == 0,
              ),
            ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Показать',
        onPrimary: () => Navigator.pop(context, _filters),
      ),
    );
  }
}
