import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_invoice_print_options.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_invoice_printer.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/timesheet_description.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_invoice_detail_cubit.dart';
import '../tt_invoice_ui.dart';
import '../tt_pdf_viewer.dart';
import '../tt_report_ui.dart';
import '../widgets/tt_invoice_print_sheet.dart';
import '../widgets/tt_invoice_sheets.dart';

enum _Action {
  edit,
  send,
  resend,
  unsend,
  viewed,
  payAll,
  payPart,
  commission,
  restore,
  cancel,
  delete,
}

class TtInvoiceDetailPage extends StatefulWidget {
  const TtInvoiceDetailPage({
    super.key,
    required this.invoiceId,
    required this.invoices,
    this.printer,
    this.save = saveTtReportFile,
    this.pickPdf = pickTtPdf,
  });

  final String invoiceId;
  final TtInvoicesRepository invoices;
  final TtInvoicePrinter? printer;
  final TtReportFileSaver save;
  final TtPdfPicker pickPdf;

  @override
  State<TtInvoiceDetailPage> createState() => _TtInvoiceDetailPageState();
}

class _TtInvoiceDetailPageState extends State<TtInvoiceDetailPage> {
  late final _cubit = TtInvoiceDetailCubit(
    id: widget.invoiceId,
    repository: widget.invoices,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_cubit.start());
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.timeTracking);
    }
  }

  Future<bool> _confirm(
    TtInvoice invoice, {
    required IconData icon,
    required String title,
    required String message,
    required String label,
    bool danger = false,
  }) => showAppConfirmSheet(
    context: context,
    icon: icon,
    caption: invoice.title,
    title: title,
    message: message,
    confirmLabel: label,
    danger: danger,
  );

  Future<void> _run(TtInvoice invoice, _Action action) async {
    switch (action) {
      case _Action.edit:
        final edit = await showTtInvoiceEditSheet(context, invoice);
        if (edit != null) await _cubit.edit(edit);
      case _Action.send || _Action.resend:
        final ok = await _confirm(
          invoice,
          icon: Icons.send_outlined,
          title: 'Отметить отправленным?',
          message:
              'Письмо клиенту приложение не отправляет: отправьте счёт сами '
              'или через веб-версию. Здесь изменится только статус'
              '${action == _Action.send ? ', а бухгалтерия получит уведомление.' : '.'}',
          label: 'Отметить',
        );
        if (ok) await _cubit.markSent();
      case _Action.unsend:
        final ok = await _confirm(
          invoice,
          icon: Icons.undo_rounded,
          title: 'Снять отметку «отправлен»?',
          message:
              'Счёт вернётся в черновики. Если письмо уже ушло клиенту, '
              'это его не отзовёт.',
          label: 'Снять отметку',
        );
        if (ok) await _cubit.unsend();
      case _Action.viewed:
        await _cubit.markViewed();
      case _Action.payAll:
        final ok = await _confirm(
          invoice,
          icon: Icons.done_all_rounded,
          title: 'Отметить оплаченным полностью?',
          message:
              'Будет записана оплата на весь остаток: '
              '${ttFormatMoney(invoice.balance, invoice.currency)}.',
          label: 'Записать оплату',
        );
        if (ok) await _cubit.pay(const TtPaymentInput());
      case _Action.payPart:
        final payment = await showTtPaymentSheet(context, invoice);
        if (payment != null) await _cubit.pay(payment);
      case _Action.commission:
        final result = await askTtCommission(
          context,
          title: invoice.title,
          currency: invoice.currency,
          current: invoice.commission,
        );
        if (result != null) await _cubit.saveCommission(result.amount);
      case _Action.restore:
        final ok = await _confirm(
          invoice,
          icon: Icons.restore_rounded,
          title: 'Восстановить счёт?',
          message:
              'Счёт снова станет активным: черновиком, отправленным или '
              'оплаченным — как до отмены.',
          label: 'Восстановить',
        );
        if (ok) await _cubit.restore();
      case _Action.cancel:
        final ok = await _confirm(
          invoice,
          icon: Icons.block_rounded,
          title: 'Отменить счёт?',
          message: 'Счёт будет отменён. Позже его можно восстановить.',
          label: 'Отменить счёт',
          danger: true,
        );
        if (ok) await _cubit.cancel();
      case _Action.delete:
        final ok = await _confirm(
          invoice,
          icon: Icons.delete_outline_rounded,
          title: invoice.isDraft
              ? 'Удалить черновик?'
              : 'Удалить отменённый счёт?',
          message:
              'Счёт будет удалён без возможности восстановления'
              '${invoice.isDraft ? '' : ', включая связанные платежи'}. '
              'Записи времени снова станут доступны для выставления.',
          label: 'Удалить',
          danger: true,
        );
        if (ok) await _cubit.delete();
    }
  }

  static const _send = AppSheetActionItem(
    value: _Action.send,
    icon: Icons.send_outlined,
    label: 'Отметить отправленным',
  );
  static const _payAll = AppSheetActionItem(
    value: _Action.payAll,
    icon: Icons.done_all_rounded,
    label: 'Оплачено полностью',
  );
  static const _restore = AppSheetActionItem(
    value: _Action.restore,
    icon: Icons.restore_rounded,
    label: 'Восстановить счёт',
  );

  static AppSheetActionItem<_Action>? _primary(TtInvoice invoice) {
    if (invoice.isDraft) return _send;
    if (invoice.canPay) return _payAll;
    if (invoice.canRestore) return _restore;
    return null;
  }

  static List<AppSheetActionItem<_Action>> _actions(TtInvoice invoice) => [
    if (invoice.canEdit)
      const AppSheetActionItem(
        value: _Action.edit,
        icon: Icons.edit_outlined,
        label: 'Изменить черновик',
        hint: 'Даты, налоги, скидка, примечания',
      ),
    if (invoice.canSend && !invoice.isDraft)
      const AppSheetActionItem(
        value: _Action.resend,
        icon: Icons.send_outlined,
        label: 'Отметить повторную отправку',
      ),
    if (invoice.canMarkViewed)
      const AppSheetActionItem(
        value: _Action.viewed,
        icon: Icons.schedule_send_outlined,
        label: 'Отметить: оплата в пути',
      ),
    if (invoice.canUnsend)
      const AppSheetActionItem(
        value: _Action.unsend,
        icon: Icons.undo_rounded,
        label: 'Снять отметку «отправлен»',
      ),
    if (invoice.canPay)
      const AppSheetActionItem(
        value: _Action.payPart,
        icon: Icons.payments_outlined,
        label: 'Частичная оплата',
      ),
    if (!invoice.isDraft && !invoice.isCanceled)
      const AppSheetActionItem(
        value: _Action.commission,
        icon: Icons.account_balance_outlined,
        label: 'Банк комиссия',
      ),
    if (invoice.canCancel)
      const AppSheetActionItem(
        value: _Action.cancel,
        icon: Icons.block_rounded,
        label: 'Отменить счёт',
        danger: true,
        separated: true,
      ),
    if (invoice.canDelete)
      AppSheetActionItem(
        value: _Action.delete,
        icon: Icons.delete_outline_rounded,
        label: invoice.isDraft ? 'Удалить черновик' : 'Удалить отменённый',
        danger: true,
        separated: true,
      ),
  ];

  Future<void> _more(TtInvoice invoice) async {
    final action = await showAppActionSheet<_Action>(
      context: context,
      icon: Icons.receipt_long_outlined,
      caption: invoice.status.label,
      title: invoice.title,
      actions: _actions(invoice),
    );
    if (action != null && mounted) await _run(invoice, action);
  }

  Future<void> _downloadPdf() async {
    final file = await _cubit.downloadPdf();
    if (file == null) return;
    try {
      final saved = await widget.save(file);
      if (saved && mounted) context.showAppMessage('Файл сохранён');
    } catch (_) {
      if (mounted) context.showAppMessage('Не удалось сохранить файл');
    }
  }

  Future<void> _uploadPdf(TtInvoice invoice, TtInvoicePdf? current) async {
    final TtLocalPdf? file;
    try {
      file = await widget.pickPdf();
    } catch (_) {
      if (mounted) context.showAppMessage('Не удалось открыть выбор файла');
      return;
    }
    if (file == null || !mounted) return;
    if (!file.name.toLowerCase().endsWith('.pdf')) {
      context.showAppMessage('Выберите файл в формате PDF');
      return;
    }
    final ok = await _confirm(
      invoice,
      icon: Icons.picture_as_pdf_outlined,
      title: current == null ? 'Загрузить PDF счёта?' : 'Заменить PDF счёта?',
      message:
          'Файл «${file.name}» станет PDF этого счёта.'
          '${current == null ? '' : ' Текущий PDF скроется, но сохранится в базе.'}',
      label: current == null ? 'Загрузить' : 'Заменить',
    );
    if (ok) await _cubit.replacePdf(file);
  }

  Future<void> _document(TtInvoice invoice) async {
    final text = await showAppTextPromptSheet(
      context: context,
      caption: invoice.title,
      title: 'Документ подтверждения оплаты',
      message: 'Ссылка на документ или его внутренний номер.',
      icon: Icons.link_rounded,
      hint: 'https://… или номер документа',
      confirmLabel: 'Сохранить',
      required: true,
      minLines: 1,
      maxLines: 3,
    );
    if (text != null) await _cubit.savePaymentDocument(text);
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<TtInvoiceDetailCubit, TtInvoiceDetailState>(
        bloc: _cubit,
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: (context, state) {
          context.showAppMessage(state.message!);
          if (state.deleted) _leave();
        },
        builder: (context, state) => Material(
          type: MaterialType.transparency,
          child: ResponsivePageBody(
            edgeToEdge: true,
            top: 0,
            child: Column(
              children: [
                SizedBox(
                  height: 2,
                  child: state.busy
                      ? const LinearProgressIndicator(minHeight: 2)
                      : null,
                ),
                Expanded(
                  child: RefreshIndicator.adaptive(
                    onRefresh: _cubit.refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
                      children: _content(state),
                    ),
                  ),
                ),
                if (state.invoice case final invoice?) _footer(state, invoice),
              ],
            ),
          ),
        ),
      );

  List<Widget> _content(TtInvoiceDetailState state) {
    if (state.loading) return const [TtLoadingBlock()];
    final invoice = state.invoice;
    if (invoice == null) {
      return [
        TtReportFailure(
          text: state.error ?? 'Счёт не найден',
          onRetry: _cubit.load,
        ),
      ];
    }
    final summary = ttSummarizeLines(invoice);
    return [
      if (invoice.createdBeforeSignatures) ...[
        TtNotice(
          title: 'Счёт создан без всех подписей. Нужно проверить.',
          text: ttMomentLabel(invoice.createdAt),
          icon: Icons.warning_amber_rounded,
        ),
        const SizedBox(height: 10),
      ],
      _Summary(state: state, invoice: invoice, lines: summary),
      const SizedBox(height: 10),
      _pdf(state, invoice),
      if (widget.printer case final printer?) ...[
        const SizedBox(height: 10),
        _print(printer, invoice),
      ],
      if (invoice.needsPaymentDocument ||
          invoice.paymentDocument.isNotEmpty) ...[
        const SizedBox(height: 10),
        _paymentDocument(invoice),
      ],
      if (invoice.clientNote.isNotEmpty || invoice.internalNote.isNotEmpty) ...[
        const SizedBox(height: 10),
        _Notes(invoice: invoice),
      ],
      const SizedBox(height: 10),
      _Lines(invoice: invoice, summary: summary),
      if (invoice.payments.isNotEmpty) ...[
        const SizedBox(height: 10),
        _Payments(invoice: invoice),
      ],
    ];
  }

  Widget _pdf(TtInvoiceDetailState state, TtInvoice invoice) {
    final pdf = state.pdf;
    final uploaded = pdf == null ? '' : ttMomentLabel(pdf.uploadedAt);
    return TtReportSurface(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          const AppIcon(Icons.picture_as_pdf_outlined, color: ttReportRed),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pdf?.fileName ?? 'PDF не загружен',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AppHint(
                  pdf == null
                      ? 'Загрузите готовый файл счёта'
                      : uploaded.isEmpty
                      ? 'Загруженный файл'
                      : 'Загружен $uploaded',
                ),
                if (invoice.pdfTotal case final printed?)
                  AppHint(
                    'PDF не обновлён: в нём сумма '
                    '${ttFormatMoney(printed, invoice.currency)}. '
                    'Загрузите новый PDF.',
                    error: true,
                  ),
              ],
            ),
          ),
          if (pdf != null)
            IconButton(
              onPressed: state.busy ? null : _downloadPdf,
              tooltip: 'Скачать PDF',
              icon: const AppIcon(Icons.download_rounded),
            ),
          IconButton(
            onPressed: state.busy ? null : () => _uploadPdf(invoice, pdf),
            tooltip: pdf == null ? 'Загрузить PDF' : 'Заменить PDF',
            icon: const AppIcon(Icons.upload_file_rounded),
          ),
        ],
      ),
    );
  }

  Widget _print(TtInvoicePrinter printer, TtInvoice invoice) => TtReportSurface(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: () => showTtPdf(
            context,
            name: 'Счёт ${invoice.number}.pdf',
            build: () => printer.invoice(invoice),
            save: widget.save,
          ),
          style: appButtonStyle,
          icon: const AppIcon(Icons.print_outlined, size: 19),
          label: const Text('Печатная форма'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _printChoice(printer, invoice),
          style: appButtonStyle,
          icon: const AppIcon(Icons.tune_rounded, size: 19),
          label: const Text('Состав и Word'),
        ),
        const SizedBox(height: 8),
        AppHint(
          invoice.document?.combined == null
              ? 'Сопроводительное письмо, отчёт о времени и страница счёта'
              : 'Сопроводительное письмо, общий отчёт и страница счёта',
        ),
      ],
    ),
  );

  Future<void> _printChoice(TtInvoicePrinter printer, TtInvoice invoice) async {
    final choice = await showTtInvoicePrintSheet(
      context,
      invoice: invoice,
      printer: printer,
    );
    if (choice == null || !mounted) return;
    Future<TtReportFile> build() => printer.invoice(
      invoice,
      options: choice.options,
      format: choice.format,
    );
    if (choice.format == InvoiceFileFormat.pdf) {
      await showTtPdf(
        context,
        name: 'Счёт ${invoice.number}.pdf',
        build: build,
        save: widget.save,
      );
      return;
    }
    context.showAppMessage('Готовим файл Word…');
    try {
      final file = await build();
      if (mounted)
        await exportTtReport(context, Future.value(file), widget.save);
    } catch (e) {
      if (mounted) context.showAppMessage(userErrorText(e));
    }
  }

  Future<void> _openLink(Uri link) async {
    var opened = false;
    try {
      opened = await launchUrl(link, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && mounted) {
      context.showAppMessage('Не удалось открыть ссылку');
    }
  }

  Widget _paymentDocument(TtInvoice invoice) {
    final document = invoice.paymentDocument;
    final link = Uri.tryParse(document);
    final isLink = link != null && {'http', 'https'}.contains(link.scheme);
    if (document.isEmpty) {
      return TtNotice(
        title: 'Нужен документ, подтверждающий оплату',
        text: 'Сохраните ссылку на документ или его внутренний номер.',
        icon: Icons.fact_check_outlined,
        action: FilledButton.tonal(
          onPressed: () => _document(invoice),
          style: appButtonStyle,
          child: const Text('Указать документ'),
        ),
      );
    }
    return TtNotice(
      title: 'Документ подтверждения оплаты',
      text: [
        document,
        ttMomentLabel(invoice.paymentDocumentAt),
      ].where((s) => s.isNotEmpty).join('\n'),
      color: ttReportGreen,
      icon: Icons.verified_outlined,
      action: isLink
          ? OutlinedButton(
              onPressed: () => _openLink(link),
              style: appButtonStyle,
              child: const Text('Открыть'),
            )
          : null,
    );
  }

  Widget _footer(TtInvoiceDetailState state, TtInvoice invoice) {
    final scheme = Theme.of(context).colorScheme;
    final primary = _primary(invoice);
    final rest = _actions(invoice);
    if (primary == null && rest.isEmpty) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              if (primary != null)
                Expanded(
                  child: FilledButton.icon(
                    onPressed: state.busy
                        ? null
                        : () => _run(invoice, primary.value),
                    style: appButtonStyle.merge(
                      FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                      ),
                    ),
                    icon: AppIcon(primary.icon, size: 19),
                    label: Text(
                      primary.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              if (primary != null && rest.isNotEmpty) const SizedBox(width: 8),
              if (rest.isNotEmpty && primary == null)
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: state.busy ? null : () => _more(invoice),
                    style: appButtonStyle.merge(
                      OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                      ),
                    ),
                    icon: const AppIcon(Icons.more_horiz_rounded, size: 19),
                    label: const Text('Действия'),
                  ),
                )
              else if (rest.isNotEmpty)
                AppToolButton(
                  icon: Icons.more_horiz_rounded,
                  tooltip: 'Действия',
                  busy: state.busy,
                  onPressed: () => _more(invoice),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.state,
    required this.invoice,
    required this.lines,
  });

  final TtInvoiceDetailState state;
  final TtInvoice invoice;
  final TtInvoiceLinesSummary lines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    String money(double value) => ttFormatMoney(value, invoice.currency);
    final subtitle = [
      state.clientName,
      state.projectName,
    ].where((s) => s.isNotEmpty).join(' · ');
    return TtReportSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  invoice.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TtInvoiceStatusTag(invoice.status),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(invoice.total),
              style: TextStyle(
                fontSize: 27,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ],
          Divider(height: 22, color: scheme.outlineVariant),
          TtInfoRow(
            label: 'Дата счёта',
            value: ttFormatShortIso(invoice.issueDate, withYear: true),
          ),
          TtInfoRow(
            label: 'Срок оплаты',
            value: ttFormatShortIso(invoice.dueDate, withYear: true),
          ),
          if (invoice.periodFrom.isNotEmpty && invoice.periodTo.isNotEmpty)
            TtInfoRow(
              label: 'Период работ',
              value: ttPeriodLabel(invoice.periodFrom, invoice.periodTo),
            ),
          if (lines.ownAmount && lines.worked > 0)
            TtInfoRow(
              label: 'Наработано',
              value: ttFormatMoney(lines.worked, lines.workedCurrency),
            ),
          if (invoice.discountAmount > 0)
            TtInfoRow(
              label: 'Скидка ${ttMoneyInput(invoice.discountPercent)}%',
              value: '−${money(invoice.discountAmount)}',
            ),
          if (invoice.taxAmount > 0)
            TtInfoRow(label: 'Налоги', value: money(invoice.taxAmount)),
          TtInfoRow(
            label: 'Оплачено',
            value: money(invoice.paid),
            color: invoice.paid > 0 ? context.readableInk(ttReportGreen) : null,
          ),
          if (invoice.commission > 0)
            TtInfoRow(label: 'Банк комиссия', value: money(invoice.commission)),
          TtInfoRow(
            label: 'Остаток',
            value: money(invoice.balance),
            strong: true,
            color: invoice.balance > 0 && !invoice.isDraft
                ? context.readableInk(ttReportRed)
                : null,
          ),
        ],
      ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.invoice});

  final TtInvoice invoice;

  @override
  Widget build(BuildContext context) => TtReportSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (label, text)) in [
          ('Примечание для партнёра', invoice.clientNote),
          ('Внутреннее примечание', invoice.internalNote),
        ].where((n) => n.$2.isNotEmpty).indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          AppHint(label),
          const SizedBox(height: 3),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    ),
  );
}

class _Lines extends StatefulWidget {
  const _Lines({required this.invoice, required this.summary});

  final TtInvoice invoice;
  final TtInvoiceLinesSummary summary;

  @override
  State<_Lines> createState() => _LinesState();
}

class _LinesState extends State<_Lines> {
  static const _step = 20;
  int _shown = _step;

  @override
  Widget build(BuildContext context) {
    final lines = widget.summary.visible;
    final rest = lines.length - _shown;
    return TtReportSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Строки счёта · ${lines.length}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          if (lines.isEmpty) ...[
            const SizedBox(height: 6),
            const AppHint('Строк нет'),
          ],
          for (final line in lines.take(_shown)) ...[
            Divider(
              height: 21,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            _LineRow(line: line, currency: widget.invoice.currency),
          ],
          if (rest > 0)
            TextButton(
              onPressed: () => setState(() => _shown += 50),
              child: Text('Показать ещё ${rest < 50 ? rest : 50}'),
            ),
          if (widget.summary.ownAmount) ...[
            const SizedBox(height: 10),
            AppHint(
              'Этой суммой закрыто: '
              '${ttPlural(widget.summary.closedTime, 'запись', 'записи', 'записей')} времени, '
              '${ttPlural(widget.summary.closedExpenses, 'расход', 'расхода', 'расходов')}',
            ),
          ],
        ],
      ),
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.currency});

  final TtInvoiceLine line;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = TimesheetDescription.parse(line.description);
    final source = line.sourceAmount;
    final converted =
        source != null &&
        line.sourceCurrency.isNotEmpty &&
        line.sourceCurrency != currency;
    final time = line.kind == TtInvoiceLineKind.time;
    final meta = [
      line.kind.label,
      if (line.workDate.isNotEmpty) ttFormatShortIso(line.workDate),
      if (time)
        '${ttFormatHours(line.quantity)} × '
            '${ttFormatMoney(line.unitAmount, currency)}',
      if (converted) ttFormatMoney(source, line.sourceCurrency),
    ].join(' · ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                text.task.isEmpty ? line.kind.label : text.task,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              if (text.notes.isNotEmpty)
                Text(
                  text.notes,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 3),
              AppHint(meta),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          ttFormatMoney(line.total, currency),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _Payments extends StatelessWidget {
  const _Payments({required this.invoice});

  final TtInvoice invoice;

  @override
  Widget build(BuildContext context) => TtReportSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Платежи',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        for (final payment in invoice.payments)
          TtInfoRow(
            label: [
              ttMomentLabel(payment.paidAt),
              payment.method,
              payment.note,
            ].where((s) => s.isNotEmpty).join('\n'),
            value: ttFormatMoney(payment.amount, invoice.currency),
          ),
      ],
    ),
  );
}
