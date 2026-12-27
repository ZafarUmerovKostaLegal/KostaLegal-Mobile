import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';
import '../tt_invoice_ui.dart';
import '../tt_projects_ui.dart';

enum _Tab { tasks, team, invoices }

class ProjectDashboardView extends StatefulWidget {
  const ProjectDashboardView({
    super.key,
    required this.project,
    required this.dashboard,
    required this.showInvoices,
  });

  final ProjectInfo project;
  final ProjectDashboard dashboard;
  final bool showInvoices;

  @override
  State<ProjectDashboardView> createState() => _ProjectDashboardViewState();
}

class _ProjectDashboardViewState extends State<ProjectDashboardView> {
  _Tab _tab = _Tab.tasks;

  ProjectDashboard get _data => widget.dashboard;

  String get _currency =>
      _data.currency.isEmpty ? widget.project.currency : _data.currency;

  String _money(double value) => formatMoney(value, _currency);

  @override
  Widget build(BuildContext context) {
    final bars = projectHoursBars(_data.weeks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _hours(context),
        const SizedBox(height: 8),
        _budget(context),
        const SizedBox(height: 8),
        _amounts(context),
        if (bars.isNotEmpty) ...[
          const SizedBox(height: 8),
          AdminCard(
            child: HoursChart(bars, key: ValueKey(Object.hashAll(_data.weeks))),
          ),
        ],
        const SizedBox(height: 14),
        AppSegmentedControl<_Tab>(
          showSelectedIcon: false,
          segments: [
            const ButtonSegment(value: _Tab.tasks, label: Text('Задачи')),
            const ButtonSegment(value: _Tab.team, label: Text('Команда')),
            if (widget.showInvoices)
              const ButtonSegment(value: _Tab.invoices, label: Text('Счета')),
          ],
          selected: {_tab},
          onSelectionChanged: (value) => setState(() => _tab = value.first),
        ),
        const SizedBox(height: 10),
        ...switch (_tab) {
          _Tab.tasks => _tasks(context),
          _Tab.team => _team(context),
          _Tab.invoices => _invoices(context),
        },
      ],
    );
  }

  Widget _hours(BuildContext context) => AdminCard(
    child: AdminStats([
      AdminStat(formatHours(_data.hours), 'Всего часов'),
      AdminStat(formatHours(_data.billableHours), 'Оплачиваемые'),
      AdminStat(formatHours(_data.nonBillableHours), 'Прочие'),
    ]),
  );

  Widget _budget(BuildContext context) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Бюджет', style: adminTitleStyle(context)),
        if (_data.budget.isEmpty) ...[
          const SizedBox(height: 4),
          Text('Без бюджета', style: adminNoteStyle(context)),
        ],
        for (final slice in _data.budget) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${amountOrHours(slice.spent, slice.currency)} из '
                  '${amountOrHours(slice.limit, slice.currency)}',
                  style: adminNoteStyle(context),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${slice.percent.round()}%',
                style: adminNoteStyle(
                  context,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 5),
          UsageBar(slice.percent),
          const SizedBox(height: 5),
          Text(
            slice.remaining < 0
                ? 'Перерасход '
                      '${amountOrHours(-slice.remaining, slice.currency)}'
                : 'Остаток ${amountOrHours(slice.remaining, slice.currency)}',
            style: adminNoteStyle(context).copyWith(
              color: slice.remaining < 0
                  ? context.readableInk(adminDanger)
                  : null,
            ),
          ),
        ],
        if (_data.budget.isNotEmpty && widget.project.budgetWithExpenses) ...[
          const SizedBox(height: 4),
          Text('С учётом расходов', style: adminNoteStyle(context)),
        ],
      ],
    ),
  );

  Widget _amounts(BuildContext context) => AdminCard(
    child: Column(
      children: [
        ValueRow('Сумма по ставкам', _money(_data.amount)),
        if (widget.showInvoices)
          ValueRow('Не выставлено в счетах', _money(_data.unbilled)),
        ValueRow(
          'Расходы',
          _money(_data.expenses),
          note: [
            'заявок: ${_data.expenseCount}',
            if (_data.expensesUzs > 0 && _currency != 'UZS')
              formatMoney(_data.expensesUzs, 'UZS'),
          ].join(' · '),
        ),
        ValueRow(
          'Внутренние затраты',
          _money(_data.cost),
          note: _data.costComplete
              ? null
              : 'не у всех сотрудников задана себестоимость',
        ),
      ],
    ),
  );

  Widget _card(Widget child, {VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: AdminCard(onTap: onTap, child: child),
  );

  List<Widget> _tasks(BuildContext context) => [
    if (_data.tasks.isEmpty)
      const AppEmptyState(
        icon: Icons.task_alt_rounded,
        title: 'Задач с часами нет',
      ),
    for (final task in _data.tasks)
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueRow(
              task.name,
              '${formatHours(task.hours)} ч',
              note: task.billable ? _money(task.amount) : 'Не оплачивается',
            ),
            for (final worker in task.workers)
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(worker.name, style: adminNoteStyle(context)),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${formatHours(worker.hours)} ч',
                      style: adminNoteStyle(context),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
  ];

  List<Widget> _team(BuildContext context) => [
    if (_data.team.isEmpty)
      const AppEmptyState(
        icon: Icons.groups_outlined,
        title: 'За период никто не работал',
      ),
    for (final worker in _data.team)
      _card(
        ValueRow(
          worker.name,
          '${formatHours(worker.hours)} ч',
          note: [
            'оплачиваемых ${formatHours(worker.billableHours)}',
            _money(worker.amount),
          ].join(' · '),
        ),
      ),
  ];

  List<Widget> _invoices(BuildContext context) => [
    if (_data.invoices.isEmpty)
      const AppEmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Счетов за период нет',
      ),
    for (final invoice in _data.invoices)
      _card(
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatMoney(invoice.amount, invoice.currency),
                    style: adminTitleStyle(context),
                  ),
                  if (invoice.issued case final issued?)
                    Text(
                      'от ${formatDay(issued)}',
                      style: adminNoteStyle(context),
                    ),
                ],
              ),
            ),
            if (_status(invoice.status) case final status?)
              TtInvoiceStatusTag(status),
          ],
        ),
        onTap: invoice.id.isEmpty
            ? null
            : () => context.push(AppRoutes.timeTrackingInvoicePath(invoice.id)),
      ),
  ];

  static TtInvoiceStatus? _status(String value) {
    for (final status in TtInvoiceStatus.values) {
      if (status.code == value) return status;
    }
    return null;
  }
}

class HoursChart extends StatefulWidget {
  const HoursChart(this.bars, {super.key, this.note});

  final List<HoursBar> bars;
  final String? note;

  @override
  State<HoursChart> createState() => _HoursChartState();
}

class _HoursChartState extends State<HoursChart> {
  static const _height = 110.0;

  int? _selected;

  void _scrub(double x, double width) {
    final count = widget.bars.length;
    final index = (x / width * count).floor().clamp(0, count - 1);
    if (index != _selected) setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bars = widget.bars;
    final top = bars.map((bar) => bar.hours).reduce(max);
    final selected = _selected == null ? null : bars[_selected!];
    final muted = scheme.primary.withValues(alpha: 0.3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Часы по периодам', style: adminTitleStyle(context)),
        const SizedBox(height: 2),
        Text(
          selected == null
              ? 'Нажмите на столбец или проведите по графику'
              : '${selected.label}: ${formatHours(selected.hours)} ч, '
                    'оплачиваемых ${formatHours(selected.billable)}',
          style: adminNoteStyle(context),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: _height,
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              onHorizontalDragUpdate: (details) =>
                  _scrub(details.localPosition.dx, box.maxWidth),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, bar) in bars.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: '${bar.label}: ${formatHours(bar.hours)} ч',
                        child: GestureDetector(
                          key: ValueKey('bar-$index'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _selected = index),
                          child: Opacity(
                            opacity: _selected == null || _selected == index
                                ? 1
                                : 0.5,
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 28),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 1.5,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      _part(bar.nonBillable / top, muted),
                                      if (bar.nonBillable > 0 &&
                                          bar.billable > 0)
                                        const SizedBox(height: 2),
                                      _part(bar.billable / top, scheme.primary),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(bars.first.label, style: adminNoteStyle(context)),
            if (bars.length > 1)
              Text(bars.last.label, style: adminNoteStyle(context)),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            _legend(context, scheme.primary, 'Оплачиваемые'),
            _legend(context, muted, 'Прочие'),
          ],
        ),
        if (widget.note case final note?) ...[
          const SizedBox(height: 6),
          Text(note, style: adminNoteStyle(context)),
        ],
      ],
    );
  }

  Widget _part(double share, Color color) => share <= 0
      ? const SizedBox.shrink()
      : Container(
          height: max(2, share * (_height - 6)),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        );

  Widget _legend(BuildContext context, Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: adminNoteStyle(context)),
    ],
  );
}
