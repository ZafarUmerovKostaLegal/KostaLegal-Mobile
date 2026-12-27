import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/repositories/tt_combined_templates.dart';
import '../../domain/repositories/tt_invoice_printer.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/tt_combined_logic.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_combined_invoice_cubit.dart';
import '../tt_invoice_ui.dart';
import '../tt_pdf_viewer.dart';
import '../tt_report_ui.dart';
import '../widgets/tt_combined_projects_sheet.dart';

class TtCombinedInvoicePage extends StatefulWidget {
  const TtCombinedInvoicePage({
    super.key,
    required this.invoices,
    required this.reports,
    required this.templates,
    required this.printer,
    this.save = saveTtReportFile,
    this.today,
  });

  final TtInvoicesRepository invoices;
  final TtReportsRepository reports;
  final TtCombinedTemplates templates;
  final TtInvoicePrinter printer;
  final TtReportFileSaver save;
  final DateTime? today;

  @override
  State<TtCombinedInvoicePage> createState() => _TtCombinedInvoicePageState();
}

class _TtCombinedInvoicePageState extends State<TtCombinedInvoicePage> {
  static const _removeTemplate = '';

  late final _cubit = TtCombinedInvoiceCubit(
    invoices: widget.invoices,
    reports: widget.reports,
    templates: widget.templates,
    today: widget.today ?? DateTime.now(),
  );
  final _number = TextEditingController();
  final _feeTitle = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_cubit.start());
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    _number.dispose();
    _feeTitle.dispose();
    super.dispose();
  }

  Future<void> _finish(CombinedOutcome outcome) async {
    if (outcome.problems.isNotEmpty) {
      await showAppSheet<void>(
        context: context,
        builder: (context) => AppSheetLayout(
          header: AppSheetHeader(
            icon: Icons.warning_amber_rounded,
            iconColor: ttReportAmber,
            caption: 'Общий счёт',
            title: 'Создано счетов: ${outcome.count}. Есть проблемы',
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final problem in outcome.problems)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TtNotice(title: problem),
                ),
            ],
          ),
          footer: AppSheetFooterButtons(
            primaryLabel: 'Открыть счёт',
            onPrimary: () => Navigator.of(context).pop(),
          ),
        ),
      );
    } else if (outcome.count > 1) {
      context.showAppMessage('Создано счетов: ${outcome.count}');
    }
    if (!mounted) return;
    if (context.canPop()) {
      context.pop(outcome.id);
    } else {
      context.go(AppRoutes.timeTrackingInvoicePath(outcome.id));
    }
  }

  Future<void> _pickTemplate(TtCombinedInvoiceState state) async {
    final current = state.template;
    final id = await showAppActionSheet<String>(
      context: context,
      icon: Icons.bookmark_outline_rounded,
      caption: 'Хранятся на этом устройстве',
      title: 'Шаблоны общего счёта',
      actions: [
        for (final template in state.templates)
          AppSheetActionItem(
            value: template.id,
            icon: Icons.bookmark_outline_rounded,
            label: template.name,
            hint: [
              state.clientName(template.payerId),
              ttPlural(
                template.projectIds.length,
                'проект',
                'проекта',
                'проектов',
              ),
            ].where((s) => s.isNotEmpty).join(' · '),
            selected: template.id == state.templateId,
          ),
        if (current != null)
          AppSheetActionItem(
            value: _removeTemplate,
            icon: Icons.delete_outline_rounded,
            label: 'Удалить «${current.name}»',
            danger: true,
            separated: true,
          ),
      ],
    );
    if (id == null) return;
    if (id == _removeTemplate) {
      await _cubit.removeTemplate(current!.id);
      return;
    }
    _cubit.applyTemplate(id);
    _feeTitle.text = _cubit.state.feeTitle;
  }

  Future<void> _saveTemplate(TtCombinedInvoiceState state) async {
    final name = await showAppTextPromptSheet(
      context: context,
      caption: 'Общий счёт',
      title: 'Сохранить шаблон',
      message:
          'Запомнятся плательщики, проекты, название услуг и вид отчёта. '
          'Шаблон с тем же названием заменится.',
      icon: Icons.bookmark_add_outlined,
      hint: 'Название шаблона',
      confirmLabel: 'Сохранить',
      initialValue: state.template?.name ?? '',
      required: true,
      minLines: 1,
      maxLines: 1,
      maxLength: 80,
    );
    if (name != null) await _cubit.saveTemplate(name, _feeTitle.text);
  }

  Future<void> _pickPayer(TtCombinedInvoiceState state, int index) async {
    final picked = await pickTtInvoiceClient(
      context,
      clients: state.clients,
      selected: state.payers[index].clientId,
    );
    if (picked != null) _cubit.setPayer(index, picked.id);
  }

  Future<void> _editPercent(TtCombinedInvoiceState state, int index) async {
    final payer = state.payers[index];
    final name = state.clientName(payer.clientId);
    final raw = await showAppTextPromptSheet(
      context: context,
      caption: name.isEmpty ? 'Компания ${index + 1}' : name,
      title: 'Доля в процентах',
      icon: Icons.percent_rounded,
      hint: '50',
      confirmLabel: 'Готово',
      initialValue: ttMoneyInput(payer.percent),
      required: true,
      minLines: 1,
      maxLines: 1,
    );
    if (raw != null) _cubit.setPercent(index, raw);
  }

  Future<void> _pickProjects(TtCombinedInvoiceState state) async {
    final choice = await pickCombinedProjects(
      context,
      directory: state.directory,
      projects: state.openProjects,
      confirmed: state.confirmed,
      selected: state.projectIds,
    );
    if (choice == null) return;
    _cubit.setProjects(choice.ids, confirmedPeriod: choice.confirmedPeriod);
  }

  Future<void> _pickPeriod(TtCombinedInvoiceState state) async {
    final from = ttParseIsoDate(state.from) ?? _cubit.today;
    final range = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(_cubit.today.year + 1, 12, 31),
      helpText: 'Период работ',
      initialDateRange: DateTimeRange(
        start: from,
        end: ttParseIsoDate(state.to) ?? from,
      ),
    );
    if (range == null) return;
    _cubit.setPeriod(ttIsoDate(range.start), ttIsoDate(range.end));
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    unawaited(_cubit.submit(number: _number.text, feeTitle: _feeTitle.text));
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<TtCombinedInvoiceCubit, TtCombinedInvoiceState>(
        bloc: _cubit,
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: (context, state) => context.showAppMessage(state.message!),
      ),
      BlocListener<TtCombinedInvoiceCubit, TtCombinedInvoiceState>(
        bloc: _cubit,
        listenWhen: (a, b) => a.outcome != b.outcome,
        listener: (_, state) => _finish(state.outcome!),
      ),
    ],
    child: BlocBuilder<TtCombinedInvoiceCubit, TtCombinedInvoiceState>(
      bloc: _cubit,
      builder: (context, state) => Material(
        type: MaterialType.transparency,
        child: ResponsivePageBody(
          edgeToEdge: true,
          top: 0,
          child: Column(
            children: [
              Expanded(
                child: IgnorePointer(
                  ignoring: state.submitting,
                  child: ListView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                    children: _content(state),
                  ),
                ),
              ),
              if (!state.loading && state.error == null) _footer(state),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _content(TtCombinedInvoiceState state) {
    if (state.loading) return const [TtLoadingBlock()];
    if (state.error case final error?) {
      return [TtReportFailure(text: error, onRetry: _cubit.start)];
    }
    const gap = SizedBox(height: 10);
    return [
      _payers(state),
      gap,
      _projects(state),
      gap,
      _terms(state),
      gap,
      _view(state),
      if (state.loadingLines) ...[gap, const TtLoadingBlock()],
      for (final notice in _notices(state)) ...[gap, notice],
      if (state.hasLines) ...[gap, _Shares(state)],
      gap,
      OutlinedButton.icon(
        onPressed: () => _saveTemplate(state),
        style: appButtonStyle,
        icon: const AppIcon(Icons.bookmark_add_outlined, size: 19),
        label: const Text('Сохранить как шаблон'),
      ),
    ];
  }

  Widget _payers(TtCombinedInvoiceState state) {
    final problem = state.split ? splitProblem(state.payers) : null;
    return TtReportSurface(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.templates.isNotEmpty)
            AppLabeledField(
              label: 'Шаблон',
              child: AppPickerField(
                value: state.template?.name,
                placeholder: 'Выберите шаблон',
                leading: Icons.bookmark_outline_rounded,
                onTap: () => _pickTemplate(state),
              ),
            ),
          if (!state.split)
            AppLabeledField(
              label: 'Плательщик',
              required: true,
              child: AppPickerField(
                value: _name(state, 0),
                placeholder: 'Выберите клиента',
                onTap: () => _pickPayer(state, 0),
              ),
            )
          else ...[
            const Text(
              'Плательщики',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            const AppHint(
              'Каждая компания получит отдельный счёт. Часы и расходы '
              'закроются первым.',
            ),
            const SizedBox(height: 10),
            for (final i in state.payers.indexed) _payer(state, i.$1),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  problem,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.readableInk(ttReportRed),
                  ),
                ),
              ),
          ],
          Wrap(
            spacing: 4,
            children: [
              if (state.payers.length < combinedMaxPayers)
                TextButton.icon(
                  onPressed: _cubit.addPayer,
                  icon: const AppIcon(Icons.add_rounded, size: 19),
                  label: Text(
                    state.split
                        ? 'Добавить компанию'
                        : 'Разделить между компаниями',
                  ),
                ),
              if (state.split && !state.evenSplit)
                TextButton(
                  onPressed: _cubit.splitEvenly,
                  child: const Text('Поровну'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String? _name(TtCombinedInvoiceState state, int index) {
    final name = state.clientName(state.payers[index].clientId);
    return name.isEmpty ? null : name;
  }

  Widget _payer(TtCombinedInvoiceState state, int index) {
    final amounts = state.amounts;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppPickerField(
            value: _name(state, index),
            placeholder: 'Компания ${index + 1}',
            onTap: () => _pickPayer(state, index),
          ),
          Row(
            children: [
              TextButton(
                onPressed: () => _editPercent(state, index),
                child: Text('${ttMoneyInput(state.payers[index].percent)}%'),
              ),
              Expanded(
                child: state.hasLines && state.moneyProblem == null
                    ? AppHint(ttFormatMoney(amounts[index], state.currency))
                    : const SizedBox.shrink(),
              ),
              if (index > 0)
                IconButton(
                  onPressed: () => _cubit.removePayer(index),
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Убрать компанию',
                  icon: const AppIcon(Icons.close_rounded, size: 18),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _projects(TtCombinedInvoiceState state) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          state.projectIds.isEmpty
              ? 'Проекты'
              : 'Проекты · ${state.projectIds.length}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        if (state.projectIds.isEmpty)
          const AppHint('Часы и расходы этих проектов попадут в счёт'),
        for (final project in state.projects)
          Row(
            key: ValueKey(project.id),
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    AppHint(
                      [
                        state.clientName(project.clientId),
                        project.currency,
                      ].where((s) => s.isNotEmpty).join(' · '),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _cubit.setProjects([
                  for (final id in state.projectIds)
                    if (id != project.id) id,
                ]),
                tooltip: 'Убрать проект',
                icon: const AppIcon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: OutlinedButton.icon(
            onPressed: () => _pickProjects(state),
            style: appButtonStyle,
            icon: const AppIcon(Icons.add_rounded, size: 19),
            label: Text(
              state.projectIds.isEmpty ? 'Выбрать проекты' : 'Изменить выбор',
            ),
          ),
        ),
      ],
    ),
  );

  Widget _terms(TtCombinedInvoiceState state) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppLabeledField(
          label: 'Период работ',
          child: AppPickerField(
            value: ttPeriodLabel(state.from, state.to),
            placeholder: '',
            icon: Icons.date_range_outlined,
            onTap: () => _pickPeriod(state),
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
          label: state.split ? 'Номер первого счёта' : 'Номер',
          child: AppTextField(
            controller: _number,
            hint: 'Пусто — номер присвоится сам',
            capitalize: false,
            maxLength: 64,
          ),
        ),
        AppLabeledField(
          label: 'Название услуг в отчёте',
          child: AppTextField(
            controller: _feeTitle,
            hint: 'Fees for services in the period of…',
            lines: 2,
            maxLength: 500,
          ),
        ),
      ],
    ),
  );

  Widget _view(TtCombinedInvoiceState state) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppLabeledField(
          label: 'Доли проектов',
          child: _choice(
            CombinedAllocation.values,
            state.allocation,
            (value) => value.label,
            _cubit.setAllocation,
          ),
        ),
        AppLabeledField(
          label: 'Вид отчёта',
          child: _choice(
            CombinedLayout.values,
            state.layout,
            (value) => value.label,
            _cubit.setLayout,
          ),
        ),
        TtToggle(
          title: 'Этот счёт — без всех подписей',
          hint: 'Разово, настройки проектов не меняются',
          value: state.skipOnce,
          onChanged: state.loadingLines ? null : _cubit.setSkipOnce,
        ),
      ],
    ),
  );

  static Widget _choice<T extends Object>(
    List<T> values,
    T selected,
    String Function(T value) label,
    ValueChanged<T> onChanged,
  ) => SizedBox(
    width: double.infinity,
    child: AppSegmentedControl<T>(
      showSelectedIcon: false,
      segments: [
        for (final value in values)
          ButtonSegment(
            value: value,
            label: Text(
              label(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {selected},
      onSelectionChanged: (value) => onChanged(value.first),
    ),
  );

  List<Widget> _notices(TtCombinedInvoiceState state) {
    final retry = OutlinedButton(
      onPressed: _cubit.loadLines,
      style: appButtonStyle,
      child: const Text('Проверить снова'),
    );
    return [
      if (state.unsigned.isNotEmpty)
        TtNotice(
          title: 'Нет полностью подписанного отчёта за этот период',
          text: [
            for (final name in state.unsigned) '• $name',
            'Завершите подписание, измените период или включите исключение.',
          ].join('\n'),
          icon: Icons.draw_outlined,
          action: retry,
        ),
      if (state.failures.isNotEmpty)
        TtNotice(
          color: ttReportRed,
          icon: Icons.error_outline_rounded,
          title: 'Часть проектов не загрузилась',
          text: state.failures.join('\n'),
          action: retry,
        ),
      for (final row in state.unpaid)
        TtUnpaidNotice(row.expenses, project: row.project),
      if (state.unpaid.isNotEmpty) retry,
      if (state.moneyProblem case final problem?)
        TtNotice(
          color: ttReportRed,
          icon: Icons.currency_exchange_rounded,
          title: 'Сумму нельзя посчитать',
          text: problem,
        ),
      if (state.leftOut > 0)
        TtNotice(
          color: ttReportBlue,
          title:
              'Не войдут в счёт: '
              '${ttPlural(state.leftOut, 'запись', 'записи', 'записей')}',
          text: 'Их нет в отчёте, который подписали партнёры.',
        ),
    ];
  }

  Widget _footer(TtCombinedInvoiceState state) {
    final ready = state.hasLines && state.moneyProblem == null;
    final count = state.payers.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ready)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: state.submitting
                    ? null
                    : () => showTtPdf(
                        context,
                        name: 'Общий отчёт.pdf',
                        build: () async => widget.printer.report(
                          await _cubit.report(_feeTitle.text),
                        ),
                        save: widget.save,
                      ),
                icon: const AppIcon(Icons.visibility_outlined, size: 19),
                label: const Text('Предпросмотр отчёта'),
              ),
            ),
          ),
        TtInvoiceFooter(
          total: TtTotalText(
            ready ? ttFormatMoney(state.total, state.currency) : '—',
          ),
          busy: state.submitting || state.loadingLines,
          label: state.packs == null
              ? 'Загрузить часы'
              : count == 1
              ? 'Создать счёт'
              : 'Создать ${ttPlural(count, 'счёт', 'счёта', 'счетов')}',
          onPressed: state.packs == null ? _cubit.loadLines : _submit,
        ),
      ],
    );
  }
}

class _Shares extends StatelessWidget {
  const _Shares(this.state);

  final TtCombinedInvoiceState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    String money(double value) => ttFormatMoney(value, state.currency);
    final broken = state.moneyProblem != null;
    return TtReportSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Состав счёта',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TtInfoRow(label: 'Часы', value: ttFormatHours(state.hours)),
          if (!broken) ...[
            TtInfoRow(label: 'Услуги', value: money(state.fees)),
            if (state.expenses != 0)
              TtInfoRow(label: 'Расходы', value: money(state.expenses)),
            Divider(height: 18, color: scheme.outlineVariant),
            for (final share in state.shares)
              TtInfoRow(
                label: '${share.name} · ${share.percent.toStringAsFixed(2)}%',
                value: money(share.total),
              ),
          ],
        ],
      ),
    );
  }
}
