import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_report.dart';
import '../../domain/repositories/expense_report_repository.dart';
import '../bloc/expense_report_cubit.dart';
import 'expense_choice_group.dart';

Future<ExpenseReportFilters?> showExpenseReportFilters(
  BuildContext context, {
  required ExpenseReportScope scope,
  required ExpenseReportFilters filters,
}) => showAppSheet<ExpenseReportFilters>(
  context: context,
  builder: (_) => _FiltersSheet(scope: scope, initial: filters),
);

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.scope, required this.initial});

  final ExpenseReportScope scope;
  final ExpenseReportFilters initial;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late ExpenseReportFilters _filters = widget.initial;

  Set<T> _toggled<T>(Set<T> values, T value) => values.contains(value)
      ? values.difference({value})
      : values.union({value});

  void _set(ExpenseReportFilters filters) => setState(() => _filters = filters);

  @override
  Widget build(BuildContext context) {
    final f = _filters;
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.tune_rounded,
        caption: 'Отчётность',
        title: 'Фильтры',
        subtitle: f.activeCount == 0
            ? 'Без фильтров'
            : 'Активно: ${f.activeCount}',
        trailing: TextButton(
          onPressed: f.activeCount == 0
              ? null
              : () => _set(const ExpenseReportFilters()),
          child: const Text('Сбросить'),
        ),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.scope == ExpenseReportScope.company)
            ExpenseChoiceGroup<String>(
              title: 'Тип расхода',
              options: ExpenseCatalog.typesFor(ExpenseSection.company),
              selected: f.types.contains,
              onTap: (v) => _set(f.copyWith(types: _toggled(f.types, v))),
            ),
          ExpenseChoiceGroup<ExpenseStatus>(
            title: 'Статус',
            options: {for (final s in expenseReportStatuses) s: s.label},
            selected: f.statuses.contains,
            onTap: (v) => _set(f.copyWith(statuses: _toggled(f.statuses, v))),
          ),
          ExpenseChoiceGroup<String>(
            title: 'Способ оплаты',
            options: ExpenseCatalog.payments,
            selected: f.payments.contains,
            onTap: (v) => _set(f.copyWith(payments: _toggled(f.payments, v))),
          ),
          ExpenseChoiceGroup<bool?>(
            title: 'Возмещение',
            options: const {
              null: 'Все',
              true: 'Возмещаемые',
              false: 'Невозмещаемые',
            },
            selected: (v) => f.reimbursable == v,
            onTap: (v) => _set(f.copyWith(reimbursable: () => v)),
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

Future<ExpenseReportFile?> showExpenseReportExport(
  BuildContext context,
  ExpenseReportCubit cubit,
) => showAppSheet<ExpenseReportFile>(
  context: context,
  builder: (_) => BlocProvider.value(value: cubit, child: const _ExportSheet()),
);

class _ExportSheet extends StatefulWidget {
  const _ExportSheet();

  @override
  State<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<_ExportSheet> {
  late final _title = TextEditingController(
    text: context.read<ExpenseReportCubit>().state.scope.title,
  );

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _export(ExpenseReportExport kind) async {
    final navigator = Navigator.of(context);
    final file = await context.read<ExpenseReportCubit>().export(
      kind,
      title: _title.text,
    );
    if (file != null && mounted) navigator.pop(file);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ExpenseReportCubit, ExpenseReportState>(
    builder: (context, state) {
      final cubit = context.read<ExpenseReportCubit>();
      final busy = state.exporting != null;
      final error = state.exportError;
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.table_view_outlined,
          caption: 'Отчётность',
          title: 'Выгрузка в Excel',
          subtitle: 'Записей: ${state.visible.length}',
          onClose: () => Navigator.of(context).maybePop(),
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (error != null) ...[
              AppErrorBanner(error),
              const SizedBox(height: 12),
            ],
            AppLabeledField(
              label: 'Название отчёта',
              child: AppTextField(
                controller: _title,
                hint: state.scope.title,
                maxLength: 150,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: busy ? null : () => _export(ExpenseReportExport.full),
              style: appButtonStyle,
              child: _BusyLabel(
                busy: state.exporting == ExpenseReportExport.full,
                text: 'Полный отчёт со сводкой',
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(
                  child: AppSectionTitle('Столбцы для своей таблицы'),
                ),
                TextButton(
                  onPressed: busy ? null : cubit.resetColumns,
                  child: const Text('По умолчанию'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final column in ExpenseReportColumn.values)
                  ChoiceChip(
                    label: Text(column.label),
                    selected: state.columns.contains(column),
                    onSelected: busy ? null : (_) => cubit.toggleColumn(column),
                  ),
              ],
            ),
          ],
        ),
        footer: OutlinedButton(
          onPressed: busy ? null : () => _export(ExpenseReportExport.table),
          style: appButtonStyle,
          child: _BusyLabel(
            busy: state.exporting == ExpenseReportExport.table,
            text: 'Таблица из ${state.columns.length} столбцов',
          ),
        ),
      );
    },
  );
}

class _BusyLabel extends StatelessWidget {
  const _BusyLabel({required this.busy, required this.text});

  final bool busy;
  final String text;

  @override
  Widget build(BuildContext context) => busy
      ? const SizedBox.square(dimension: 18, child: AppSpinner(strokeWidth: 2))
      : Text(text);
}
