import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_sheet.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../expense_ui.dart';
import 'corporate_card_filters_sheet.dart';
import 'expense_person_picker.dart';

typedef ExpensePeopleLoader =
    Future<Either<Failure, List<ExpensePerson>>> Function();

Future<ExpenseFilters?> showExpenseFiltersSheet(
  BuildContext context, {
  required ExpenseSection section,
  required ExpenseFilters filters,
  bool companyExpenses = false,
  ExpensePeopleLoader? authors,
  ExpensePeopleLoader? partners,
}) {
  return showAppSheet<ExpenseFilters>(
    context: context,
    builder: (_) => _FiltersSheet(
      section: section,
      initial: filters,
      companyExpenses: companyExpenses,
      authors: authors,
      partners: section == ExpenseSection.partners ? partners : null,
    ),
  );
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({
    required this.section,
    required this.initial,
    required this.companyExpenses,
    required this.authors,
    required this.partners,
  });

  final ExpenseSection section;
  final ExpenseFilters initial;
  final bool companyExpenses;
  final ExpensePeopleLoader? authors;
  final ExpensePeopleLoader? partners;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late ExpenseFilters _filters = widget.initial;

  Future<void> _pickDates() async {
    final picked = await pickExpenseDates(
      context,
      _filters.dates?.$1,
      _filters.dates?.$2,
    );
    if (picked == null || !mounted) return;
    setState(
      () => _filters = _filters.copyWith(
        period: ExpensePeriod.all,
        dates: () => (picked.start, picked.end),
      ),
    );
  }

  Future<void> _pickPerson(
    String title,
    ExpensePeopleLoader load,
    ValueChanged<ExpensePerson> onPicked,
  ) async {
    final result = await load();
    if (!mounted) return;
    final people = result.fold((f) {
      context.showAppMessage(f.message);
      return null;
    }, (list) => list);
    if (people == null) return;
    final chosen = await showExpensePersonPicker(context, title, people);
    if (chosen != null && mounted) setState(() => onPicked(chosen));
  }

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
            value: _filters.dates == null ? _filters.period : null,
            onChanged: (p) => setState(
              () => _filters = _filters.copyWith(
                period: p ?? ExpensePeriod.all,
                dates: () => null,
              ),
            ),
          ),
          const SizedBox(height: 10),
          AppPickerField(
            icon: Icons.date_range_outlined,
            placeholder: 'Свои даты',
            value: switch (_filters.dates) {
              (final from, final to) =>
                '${formatExpenseDate(from)} – ${formatExpenseDate(to)}',
              null => null,
            },
            onTap: _pickDates,
            onClear: _filters.dates == null
                ? null
                : () => setState(
                    () => _filters = _filters.copyWith(dates: () => null),
                  ),
          ),
          if (widget.partners case final load?) ...[
            title('Партнёр'),
            AppPickerField(
              icon: Icons.person_outline_rounded,
              placeholder: 'Все партнёры',
              value: _filters.partner?.name,
              onTap: () => _pickPerson(
                'Партнёр',
                load,
                (p) => _filters = _filters.copyWith(partner: () => p),
              ),
              onClear: _filters.partner == null
                  ? null
                  : () => setState(
                      () => _filters = _filters.copyWith(partner: () => null),
                    ),
            ),
          ],
          if (widget.authors case final load?) ...[
            title('Автор'),
            AppPickerField(
              icon: Icons.person_outline_rounded,
              placeholder: 'Все авторы',
              value: _filters.author?.name,
              onTap: () => _pickPerson(
                'Автор',
                load,
                (p) => _filters = _filters.copyWith(author: () => p),
              ),
              onClear: _filters.author == null
                  ? null
                  : () => setState(
                      () => _filters = _filters.copyWith(author: () => null),
                    ),
            ),
          ],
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
          title('Порядок'),
          choices<ExpenseSort>(
            options: {for (final s in ExpenseSort.values) s: s.label},
            value: _filters.sort,
            onChanged: (s) =>
                setState(() => _filters = _filters.copyWith(sort: s)),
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
