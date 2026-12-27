import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/expense_report.dart';
import '../../domain/repositories/expense_report_repository.dart';
import '../bloc/expense_report_cubit.dart';
import '../expense_ui.dart';
import '../widgets/corporate_card_filters_sheet.dart';
import '../widgets/expense_record_tile.dart';
import '../widgets/expense_report_blocks.dart';
import '../widgets/expense_report_sheets.dart';

typedef ExpenseReportSaver = Future<bool> Function(ExpenseReportFile file);

Future<bool> saveExpenseReport(ExpenseReportFile file) async =>
    await FilePicker.saveFile(fileName: file.name, bytes: file.bytes) != null;

const _pageSize = 30;

class ExpenseReportPage extends StatefulWidget {
  const ExpenseReportPage({
    super.key,
    this.save = saveExpenseReport,
    this.onOpen,
  });

  final ExpenseReportSaver save;
  final ValueChanged<String>? onOpen;

  @override
  State<ExpenseReportPage> createState() => _ExpenseReportPageState();
}

class _ExpenseReportPageState extends State<ExpenseReportPage> {
  int _shown = _pageSize;

  ExpenseReportCubit get _cubit => context.read<ExpenseReportCubit>();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  void _open(String id) {
    final open = widget.onOpen;
    open == null ? context.push(AppRoutes.expenseDetailPath(id)) : open(id);
  }

  Future<void> _pickDates() async {
    final cubit = _cubit;
    final range = cubit.state.range;
    final picked = await pickExpenseDates(context, range.from, range.to);
    if (picked != null && mounted) {
      await cubit.setDates(picked.start, picked.end);
    }
  }

  Future<void> _openFilters() async {
    final cubit = _cubit;
    final chosen = await showExpenseReportFilters(
      context,
      scope: cubit.state.scope,
      filters: cubit.state.filters,
    );
    if (chosen != null && mounted) cubit.setFilters(chosen);
  }

  Future<void> _openExport() async {
    final file = await showExpenseReportExport(context, _cubit);
    if (file == null || !mounted) return;
    try {
      final saved = await widget.save(file);
      if (saved && mounted) context.showAppMessage('Файл сохранён');
    } catch (_) {
      if (mounted) context.showAppMessage('Не удалось сохранить файл');
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<ExpenseReportCubit, ExpenseReportState>(
        listenWhen: (a, b) => a.rows != b.rows || a.filters != b.filters,
        listener: (_, _) => setState(() => _shown = _pageSize),
        builder: (context, state) => ResponsivePageBody(
          edgeToEdge: true,
          child: RefreshIndicator.adaptive(
            onRefresh: _cubit.load,
            child: Builder(
              builder: (context) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  top: 8,
                  bottom: PageInsets.bottomOf(context),
                ),
                children: withPageGutter([
                  ..._controls(context, state),
                  const SizedBox(height: 12),
                  ..._content(context, state),
                ]),
              ),
            ),
          ),
        ),
      );

  List<Widget> _controls(BuildContext context, ExpenseReportState state) => [
    AppSegmentedControl<ExpenseReportScope>(
      showSelectedIcon: false,
      segments: [
        for (final scope in ExpenseReportScope.values)
          ButtonSegment(value: scope, label: Text(scope.label)),
      ],
      selected: {state.scope},
      onSelectionChanged: (v) => _cubit.setScope(v.first),
    ),
    const SizedBox(height: 10),
    PageBleed(
      child: SizedBox(
        height: 40,
        child: ListView(
          padding: PageInsets.horizontal(context),
          scrollDirection: Axis.horizontal,
          children: [
            for (final period in ExpenseReportPeriod.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(period.label),
                  selected: state.period == period,
                  onSelected: (_) => _cubit.setPeriod(period),
                ),
              ),
          ],
        ),
      ),
    ),
    const SizedBox(height: 8),
    Row(
      children: [
        if (state.canShift) ...[
          AppToolButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Предыдущий период',
            onPressed: () => _cubit.shift(-1),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: AppPickerField(
            value: expenseRangeLabel(state.range),
            placeholder: 'За всё время',
            icon: Icons.date_range_rounded,
            onTap: _pickDates,
          ),
        ),
        if (state.canShift) ...[
          const SizedBox(width: 8),
          AppToolButton(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Следующий период',
            onPressed: () => _cubit.shift(1),
          ),
        ],
      ],
    ),
  ];

  List<Widget> _content(BuildContext context, ExpenseReportState state) {
    final error = state.error;
    if (state.loading && state.rows.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 56),
          child: Center(child: AppSpinner()),
        ),
      ];
    }
    if (error != null) {
      return [
        AppEmptyState(
          icon: Icons.cloud_off_rounded,
          title: 'Не удалось загрузить отчёт',
          text: error,
          action: FilledButton.tonal(
            onPressed: _cubit.load,
            style: appButtonStyle,
            child: const Text('Повторить'),
          ),
        ),
      ];
    }
    if (state.rows.isEmpty) {
      return const [
        AppEmptyState(
          icon: Icons.insert_chart_outlined_rounded,
          title: 'За этот период расходов нет',
          text: 'Выберите другой период',
        ),
      ];
    }
    final theme = Theme.of(context);
    final rows = state.visible;
    final summary = state.summary;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'Сводка за период',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (state.loading) ...[
            const SizedBox.square(
              dimension: 16,
              child: AppSpinner(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
          ],
          AppToolButton(
            icon: Icons.tune_rounded,
            tooltip: 'Фильтры',
            badge: state.filters.activeCount,
            onPressed: _openFilters,
          ),
          if (rows.isNotEmpty && !state.loading) ...[
            const SizedBox(width: 8),
            AppToolButton(
              icon: Icons.table_view_outlined,
              tooltip: 'Выгрузка в Excel',
              onPressed: _openExport,
            ),
          ],
        ],
      ),
      const SizedBox(height: 10),
      if (rows.isEmpty)
        AppEmptyState(
          icon: Icons.manage_search_rounded,
          title: 'Ничего не найдено',
          text: 'Загружено записей: ${state.rows.length}. Измените фильтры',
          action: OutlinedButton(
            onPressed: () => _cubit.setFilters(const ExpenseReportFilters()),
            style: appButtonStyle,
            child: const Text('Сбросить фильтры'),
          ),
        )
      else ...[
        ExpenseReportTotals(summary: summary, loaded: state.rows.length),
        const SizedBox(height: 8),
        for (final (title, slices) in [
          (
            state.scope == ExpenseReportScope.partner
                ? 'По категориям, UZS'
                : 'По типам расхода, UZS',
            summary.byType,
          ),
          ('По статусам, UZS', summary.byStatus),
          ('По способу оплаты, UZS', summary.byPayment),
        ]) ...[
          ExpenseBars(
            key: ValueKey((title, state.scope)),
            title: title,
            slices: slices,
          ),
          const SizedBox(height: 8),
          if (identical(slices, summary.byType) &&
              summary.byMonth.isNotEmpty) ...[
            ExpenseBars(
              key: const ValueKey('months'),
              title: 'По месяцам, UZS',
              slices: summary.byMonth,
              limit: 12,
              latest: true,
              label: expenseMonthLabel,
            ),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 10),
        Text(
          'Заявки (${rows.length})',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        for (final e in rows.take(_shown)) ...[
          ExpenseRecordTile(
            title: e.title,
            owner: state.scope == ExpenseReportScope.partner
                ? expensePartnerLabel(e)
                : e.authorName,
            meta: [
              formatExpenseDate(e.date),
              state.scope == ExpenseReportScope.partner
                  ? expenseSubtypeName(e)
                  : expenseTypeName(e),
            ].join(' · '),
            amount: formatMoney(e.amount, currency: 'UZS'),
            tag: e.statusLabel,
            tagColor: expenseStatusColor(e.status),
            onTap: () => _open(e.id),
          ),
          const SizedBox(height: 8),
        ],
        if (rows.length > _shown)
          OutlinedButton(
            onPressed: () => setState(() => _shown += _pageSize),
            style: appButtonStyle,
            child: const Text('Показать ещё'),
          ),
      ],
    ];
  }
}
