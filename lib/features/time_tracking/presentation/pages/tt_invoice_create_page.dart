import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/timesheet_description.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_invoice_create_cubit.dart';
import '../tt_invoice_ui.dart';
import '../tt_report_ui.dart';
import '../widgets/tt_registry_sheets.dart';

class _ServiceFields {
  _ServiceFields({String description = '', String amount = ''})
    : description = TextEditingController(text: description),
      amount = TextEditingController(text: amount);

  final TextEditingController description;
  final TextEditingController amount;

  void dispose() {
    description.dispose();
    amount.dispose();
  }
}

class TtInvoiceCreatePage extends StatefulWidget {
  const TtInvoiceCreatePage({
    super.key,
    required this.invoices,
    required this.reports,
    this.today,
  });

  final TtInvoicesRepository invoices;
  final TtReportsRepository reports;
  final DateTime? today;

  @override
  State<TtInvoiceCreatePage> createState() => _TtInvoiceCreatePageState();
}

class _TtInvoiceCreatePageState extends State<TtInvoiceCreatePage> {
  late final _cubit = TtInvoiceCreateCubit(
    invoices: widget.invoices,
    reports: widget.reports,
    today: widget.today ?? DateTime.now(),
  );
  final _number = TextEditingController();
  final _fee = TextEditingController();
  final _feeNote = TextEditingController();
  final _services = <_ServiceFields>[];

  @override
  void initState() {
    super.initState();
    unawaited(_cubit.start());
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    _number.dispose();
    _fee.dispose();
    _feeNote.dispose();
    for (final service in _services) {
      service.dispose();
    }
    super.dispose();
  }

  void _listen(BuildContext context, TtInvoiceCreateState state) {
    if (state.createdId case final id?) {
      if (context.canPop()) {
        context.pop(id);
      } else {
        context.go(AppRoutes.timeTrackingInvoicePath(id));
      }
      return;
    }
    if (state.message case final text?) context.showAppMessage(text);
  }

  void _fillFee(TtInvoiceProject? project) {
    _fee.text = ttMoneyInput(project?.extraFee ?? 0);
    _feeNote.text = project?.extraFeeDescription ?? '';
  }

  void _toggleOwnAmount(TtInvoiceCreateState state, bool value) {
    if (value && _services.isEmpty) {
      _services.add(
        _ServiceFields(
          description: ttDefaultServiceDescription(state.periodTo),
          amount: ttMoneyInput(state.timeTotal),
        ),
      );
    }
    unawaited(_cubit.setOwnAmount(value));
  }

  void _removeService(_ServiceFields service) {
    setState(() => _services.remove(service));
    WidgetsBinding.instance.addPostFrameCallback((_) => service.dispose());
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    unawaited(
      _cubit.submit(
        TtInvoiceForm(
          number: _number.text,
          extraFee: _fee.text,
          extraFeeDescription: _feeNote.text,
          services: [
            for (final s in _services)
              (description: s.description.text, amount: s.amount.text),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<TtInvoiceCreateCubit, TtInvoiceCreateState>(
        bloc: _cubit,
        listenWhen: (a, b) =>
            a.messageId != b.messageId || a.createdId != b.createdId,
        listener: _listen,
      ),
      BlocListener<TtInvoiceCreateCubit, TtInvoiceCreateState>(
        bloc: _cubit,
        listenWhen: (a, b) => a.projectId != b.projectId,
        listener: (_, state) => _fillFee(state.project),
      ),
    ],
    child: BlocBuilder<TtInvoiceCreateCubit, TtInvoiceCreateState>(
      bloc: _cubit,
      builder: (context, state) => Material(
        type: MaterialType.transparency,
        child: ResponsivePageBody(
          edgeToEdge: true,
          top: 0,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                  children: _content(state),
                ),
              ),
              if (!state.loading && state.error == null) _footer(state),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(TtInvoiceCreateState state) {
    if (state.loading) return const [TtLoadingBlock()];
    if (state.error case final error?) {
      return [TtReportFailure(text: error, onRetry: _cubit.start)];
    }
    const gap = SizedBox(height: 10);
    return [
      _target(state),
      if (state.project != null) ...[
        gap,
        _period(state),
        if (state.unpaid.isNotEmpty) ...[gap, _UnpaidNotice(state.unpaid)],
        gap,
        if (state.loadingLines)
          const TtLoadingBlock()
        else ...[
          if (state.linesLoaded) ..._lines(state),
          _amounts(state),
        ],
      ],
    ];
  }

  Widget _target(TtInvoiceCreateState state) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppLabeledField(
          label: 'Клиент',
          required: true,
          child: AppPickerField(
            value: state.client?.name,
            placeholder: 'Выберите клиента',
            onTap: () async {
              final picked = await pickTtInvoiceClient(
                context,
                clients: state.directory.clients,
                selected: state.clientId,
              );
              if (picked != null) _cubit.selectClient(picked.id);
            },
          ),
        ),
        AppLabeledField(
          label: 'Проект',
          required: true,
          child: AppPickerField(
            value: state.project?.name,
            placeholder: 'Выберите проект',
            onTap: () async {
              final picked = await pickTtInvoiceProject(
                context,
                directory: state.directory,
                clientId: state.clientId,
                selected: state.projectId,
              );
              if (picked != null) await _cubit.selectProject(picked.id);
            },
          ),
        ),
        Row(
          children: [
            Expanded(
              child: TtDateField(
                label: 'Дата счёта',
                value: state.issueDate,
                onChanged: _cubit.setIssueDate,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TtDateField(
                label: 'Срок оплаты',
                value: state.dueDate,
                first: state.issueDate,
                onChanged: _cubit.setDueDate,
              ),
            ),
          ],
        ),
        AppLabeledField(
          label: 'Номер',
          child: AppTextField(
            controller: _number,
            hint: 'Пусто — номер присвоится сам',
            capitalize: false,
            maxLength: 64,
          ),
        ),
      ],
    ),
  );

  Future<void> _pickPeriod(TtInvoiceCreateState state) async {
    final from = ttParseIsoDate(state.periodFrom) ?? _cubit.today;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(_cubit.today.year + 1, 12, 31),
      helpText: 'Период работ',
      initialDateRange: DateTimeRange(
        start: from,
        end: ttParseIsoDate(state.periodTo) ?? from,
      ),
    );
    if (range == null) return;
    await _cubit.setPeriod(ttIsoDate(range.start), ttIsoDate(range.end));
  }

  Widget _period(TtInvoiceCreateState state) {
    final always = state.project!.skipsConfirmation;
    final editable = state.skipsConfirmation;
    final busy = state.loadingLines || state.savingSkip;
    return TtReportSurface(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppLabeledField(
            label: 'Период работ',
            child: AppPickerField(
              value: ttPeriodLabel(state.periodFrom, state.periodTo),
              placeholder: '',
              icon: editable
                  ? Icons.date_range_outlined
                  : Icons.lock_outline_rounded,
              onTap: () => editable
                  ? _pickPeriod(state)
                  : context.showAppMessage(
                      'Период взят из подписанного отчёта. Чтобы выбрать '
                      'другой, включите исключение ниже',
                    ),
            ),
          ),
          if (state.unsigned)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TtNotice(
                title: 'Нет полностью подписанного отчёта',
                text:
                    'Счёт создаётся по отчёту, который подписали все партнёры. '
                    'Завершите подписание или включите исключение.',
                icon: Icons.draw_outlined,
              ),
            ),
          if (!always)
            _Toggle(
              title: 'Этот счёт — без всех подписей',
              hint: 'Разово, настройки проекта не меняются',
              value: state.skipOnce,
              onChanged: busy ? null : _cubit.setSkipOnce,
            ),
          _Toggle(
            title: 'Проекту не нужны подписи партнёров',
            hint: 'Сохранится в проекте для всех будущих счетов',
            value: always,
            onChanged: busy ? null : _cubit.setSkipAlways,
          ),
        ],
      ),
    );
  }

  List<Widget> _lines(TtInvoiceCreateState state) => [
    if (state.time.isEmpty && state.expenses.isEmpty)
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: TtNotice(
          title: 'За период нет невыставленных записей',
          text: 'Всё уже включено в другие счета или времени нет.',
          color: ttReportBlue,
        ),
      ),
    if (state.time.isNotEmpty) ...[
      _Picker(
        key: const ValueKey('time'),
        title: 'Время',
        total:
            '${ttFormatHours(state.hoursTotal)} · '
            '${ttFormatMoney(state.timeTotal, state.time.first.currency)}',
        picked: state.pickedTime,
        rows: [
          for (final t in state.time)
            _PickRow(
              id: t.id,
              title: _timeTitle(t),
              hint:
                  '${ttFormatShortIso(t.workDate)} · ${ttFormatHours(t.hours)}'
                  '${t.packageCovered ? ' · в пакете' : ''}',
              amount: ttFormatMoney(t.amount, t.currency),
            ),
        ],
        onToggle: _cubit.toggleTime,
        onAll: _cubit.pickAllTime,
      ),
      const SizedBox(height: 10),
    ],
    if (state.expenses.isNotEmpty) ...[
      _Picker(
        key: const ValueKey('expenses'),
        title: 'Расходы',
        total: ttFormatMoney(
          state.chosenExpenses.fold(0, (sum, e) => sum + e.amountUsd),
          'USD',
        ),
        picked: state.pickedExpenses,
        rows: [
          for (final e in state.expenses)
            _PickRow(
              id: e.id,
              title: e.description.isEmpty ? 'Расход' : e.description,
              hint: ttFormatShortIso(e.date),
              amount: ttFormatMoney(e.amountUsd, 'USD'),
            ),
        ],
        onToggle: _cubit.toggleExpense,
        onAll: _cubit.pickAllExpenses,
      ),
      const SizedBox(height: 10),
    ],
  ];

  static String _timeTitle(TtUnbilledTime entry) {
    final text = TimesheetDescription.parse(entry.description);
    final parts = [text.task, text.notes].where((s) => s.isNotEmpty);
    if (parts.isNotEmpty) return parts.join(' — ');
    return entry.taskName.isEmpty ? 'Без описания' : entry.taskName;
  }

  Widget _amounts(TtInvoiceCreateState state) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Toggle(
          title: 'Выставить свою сумму',
          hint: 'Отмеченное время закроется, а в счёт попадут ваши пункты',
          value: state.ownAmount,
          onChanged: (value) => _toggleOwnAmount(state, value),
        ),
        if (state.ownAmount) ..._ownAmount(state),
        if (!state.ownAmount) ...[
          _Toggle(
            title: 'Добавить фиксированную сумму',
            hint: 'Отдельной строкой вместе с часами',
            value: state.withExtraFee,
            onChanged: _cubit.setExtraFee,
          ),
          if (state.withExtraFee) ...[
            const SizedBox(height: 6),
            AppLabeledField(
              label: 'Сумма, ${state.invoiceCurrency}',
              required: true,
              child: AppTextField(
                controller: _fee,
                hint: '0.00',
                keyboard: ttMoneyKeyboard,
              ),
            ),
            AppLabeledField(
              label: 'Описание',
              child: AppTextField(
                controller: _feeNote,
                hint: ttExtraFeeDefaultDescription,
                maxLength: 500,
              ),
            ),
          ],
        ],
      ],
    ),
  );

  List<Widget> _ownAmount(TtInvoiceCreateState state) => [
    const SizedBox(height: 6),
    AppLabeledField(
      label: 'Валюта счёта',
      child: AppPickerField(
        value: state.ownCurrency,
        placeholder: 'Выберите валюту',
        onTap: () async {
          final picked = await pickTtCurrency(context, state.ownCurrency);
          if (picked != null) _cubit.setOwnCurrency(picked);
        },
      ),
    ),
    for (final (i, service) in _services.indexed)
      Padding(
        key: ObjectKey(service),
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: AppHint('Пункт ${i + 1}')),
                if (_services.length > 1)
                  IconButton(
                    onPressed: () => _removeService(service),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Удалить пункт',
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            AppTextField(
              controller: service.description,
              hint: 'Описание услуги',
              lines: 2,
            ),
            const SizedBox(height: 8),
            AppTextField(
              controller: service.amount,
              hint: 'Сумма, ${state.ownCurrency}',
              keyboard: ttMoneyKeyboard,
            ),
          ],
        ),
      ),
    OutlinedButton.icon(
      onPressed: () => setState(() => _services.add(_ServiceFields())),
      style: appButtonStyle,
      icon: const Icon(Icons.add_rounded, size: 19),
      label: const Text('Добавить пункт'),
    ),
    const SizedBox(height: 10),
    AppHint(
      state.chosenExpenses.isEmpty
          ? 'Курс берётся на последний день месяца перед датой счёта.'
          : 'Расходы проекта (${state.chosenExpenses.length}) добавятся '
                'отдельной строкой. Курс — на последний день месяца перед '
                'датой счёта.',
    ),
    const SizedBox(height: 10),
  ];

  String _total(TtInvoiceCreateState state) {
    final currency = state.invoiceCurrency;
    final expenses = state.expensesTotal;
    final base = state.ownAmount
        ? _services.fold<double>(
            0,
            (sum, s) => sum + (ttParseMoney(s.amount.text) ?? 0),
          )
        : state.timeTotal +
              (state.withExtraFee ? ttParseMoney(_fee.text) ?? 0 : 0);
    if (!state.ownAmount &&
        state.time.any((t) => t.currency != currency && t.amount != 0)) {
      return 'посчитает сервер';
    }
    final amount = ttFormatMoney(base + (expenses ?? 0), currency);
    return expenses == null ? '$amount + расходы' : amount;
  }

  Widget _footer(TtInvoiceCreateState state) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    _fee,
                    for (final s in _services) s.amount,
                  ]),
                  builder: (context, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppHint('Итого'),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _total(state),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 2,
                child: FilledButton(
                  onPressed: state.submitting || state.loadingLines
                      ? null
                      : _submit,
                  style: appButtonStyle.merge(
                    FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  ),
                  child: state.submitting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'Создать счёт',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.title,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String hint;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    value: value,
    onChanged: onChanged,
    title: Text(
      title,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    subtitle: AppHint(hint),
  );
}

class _UnpaidNotice extends StatelessWidget {
  const _UnpaidNotice(this.expenses);

  static const _limit = 5;

  final List<TtBlockingExpense> expenses;

  @override
  Widget build(BuildContext context) => TtNotice(
    color: ttReportRed,
    icon: Icons.block_rounded,
    title: 'Сначала закройте расходы проекта: ${expenses.length}',
    text: [
      'Счёт нельзя создать, пока возмещаемые расходы не оплачены.',
      for (final e in expenses.take(_limit))
        '• ${e.id}, ${ttExpenseStatusLabel(e.status)}'
            '${e.description.isEmpty ? '' : ' — ${e.description}'}'
            ', ${ttFormatMoney(e.amountUzs, 'UZS')}',
      if (expenses.length > _limit) '… и ещё ${expenses.length - _limit}',
    ].join('\n'),
    action: OutlinedButton(
      onPressed: () => context.push(AppRoutes.expenses),
      style: appButtonStyle,
      child: const Text('Открыть расходы'),
    ),
  );
}

class _PickRow {
  const _PickRow({
    required this.id,
    required this.title,
    required this.hint,
    required this.amount,
  });

  final String id;
  final String title;
  final String hint;
  final String amount;
}

class _Picker extends StatefulWidget {
  const _Picker({
    super.key,
    required this.title,
    required this.total,
    required this.picked,
    required this.rows,
    required this.onToggle,
    required this.onAll,
  });

  final String title;
  final String total;
  final Set<String> picked;
  final List<_PickRow> rows;
  final ValueChanged<String> onToggle;
  final ValueChanged<bool> onAll;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  static const _preview = 5;
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = widget.rows;
    final count = widget.picked.length;
    final all = count == rows.length;
    final shown = _open ? rows : rows.take(_preview);
    return TtReportSurface(
      padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Checkbox(
                tristate: true,
                value: all ? true : (count == 0 ? false : null),
                onChanged: (_) => widget.onAll(!all),
                semanticLabel: '${widget.title}: выбрать всё',
              ),
              Expanded(
                child: Text(
                  '${widget.title} · $count из ${rows.length}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: AppHint(widget.total),
                ),
              ),
            ],
          ),
          for (final row in shown)
            InkWell(
              onTap: () => widget.onToggle(row.id),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: widget.picked.contains(row.id),
                    onChanged: (_) => widget.onToggle(row.id),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                          AppHint(row.hint),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      row.amount,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (rows.length > _preview)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: TextButton(
                  onPressed: () => setState(() => _open = !_open),
                  child: Text(
                    _open ? 'Свернуть' : 'Показать все ${rows.length}',
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
