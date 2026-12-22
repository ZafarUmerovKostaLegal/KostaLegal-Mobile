import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';
import '../tt_invoice_ui.dart';
import '../tt_report_ui.dart';

Future<TtPaymentInput?> showTtPaymentSheet(
  BuildContext context,
  TtInvoice invoice,
) => showAppSheet<TtPaymentInput>(
  context: context,
  builder: (_) => _PaymentSheet(invoice: invoice),
);

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.invoice});

  final TtInvoice invoice;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  late final _amount = TextEditingController(
    text: ttMoneyInput(widget.invoice.balance),
  );
  final _method = TextEditingController();
  final _note = TextEditingController();
  String _date = '';
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _method.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final amount = ttParseMoney(_amount.text);
    final balance = widget.invoice.balance;
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Введите сумму больше нуля');
      return;
    }
    if (amount > balance + 0.005) {
      setState(
        () => _error =
            'Сумма больше остатка '
            '${ttFormatMoney(balance, widget.invoice.currency)}',
      );
      return;
    }
    final day = ttParseIsoDate(_date);
    Navigator.of(context).pop(
      TtPaymentInput(
        amount: amount,
        paidAt: day == null ? null : DateTime(day.year, day.month, day.day, 12),
        method: _method.text.trim(),
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.payments_outlined,
      caption: widget.invoice.title,
      title: 'Записать оплату',
      subtitle:
          'Остаток ${ttFormatMoney(widget.invoice.balance, widget.invoice.currency)}',
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppLabeledField(
          label: 'Сумма, ${widget.invoice.currency}',
          required: true,
          child: AppTextField(
            controller: _amount,
            hint: '0.00',
            keyboard: ttMoneyKeyboard,
          ),
        ),
        AppLabeledField(
          label: 'Дата оплаты',
          child: AppPickerField(
            value: _date.isEmpty
                ? null
                : ttFormatShortIso(_date, withYear: true),
            placeholder: 'Сейчас',
            icon: Icons.calendar_today_outlined,
            onClear: () => setState(() => _date = ''),
            onTap: () async {
              final picked = await pickTtDate(context, initial: _date);
              if (picked != null) setState(() => _date = picked);
            },
          ),
        ),
        AppLabeledField(
          label: 'Способ',
          child: AppTextField(
            controller: _method,
            hint: 'Например, банковский перевод',
          ),
        ),
        AppLabeledField(
          label: 'Комментарий',
          child: AppTextField(controller: _note, hint: 'Необязательно'),
        ),
        if (_error case final text?) AppErrorBanner(text),
      ],
    ),
    footer: AppSheetFooterButtons(primaryLabel: 'Записать', onPrimary: _save),
  );
}

Future<TtInvoiceEdit?> showTtInvoiceEditSheet(
  BuildContext context,
  TtInvoice invoice,
) => showAppSheet<TtInvoiceEdit>(
  context: context,
  enableDrag: false,
  builder: (_) => _EditSheet(invoice: invoice),
);

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.invoice});

  final TtInvoice invoice;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final TtInvoice _invoice = widget.invoice;
  late final TtInvoiceLine? _fee = _invoice.extraFeeLine;
  late String _issue = _invoice.issueDate;
  late String _due = _invoice.dueDate;
  late final _tax = _controller(ttMoneyInput(_invoice.taxPercent));
  late final _tax2 = _controller(ttMoneyInput(_invoice.tax2Percent));
  late final _discount = _controller(ttMoneyInput(_invoice.discountPercent));
  late final _clientNote = _controller(_invoice.clientNote);
  late final _internalNote = _controller(_invoice.internalNote);
  late final _feeAmount = _controller(ttMoneyInput(_fee?.total ?? 0));
  late final _feeNote = _controller(_fee?.description ?? '');
  final _controllers = <TextEditingController>[];
  String? _error;

  TextEditingController _controller(String text) {
    final controller = TextEditingController(text: text);
    _controllers.add(controller);
    return controller;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  static double? _optional(TextEditingController field) =>
      field.text.trim().isEmpty ? 0 : ttParseMoney(field.text);

  static bool _percent(double? value) =>
      value != null && value >= 0 && value <= 100;

  void _save() {
    final tax = _optional(_tax);
    final tax2 = _optional(_tax2);
    final discount = _optional(_discount);
    final fee = _optional(_feeAmount);
    final problem = !_percent(tax) || !_percent(tax2)
        ? 'Налог — число от 0 до 100'
        : !_percent(discount)
        ? 'Скидка — число от 0 до 100'
        : fee == null || fee < 0
        ? 'Фиксированная сумма — число не меньше нуля'
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(
      TtInvoiceEdit(
        issueDate: _issue,
        dueDate: _due,
        taxPercent: tax!,
        tax2Percent: tax2!,
        discountPercent: discount!,
        clientNote: _clientNote.text.trim(),
        internalNote: _internalNote.text.trim(),
        extraFee: fee!,
        extraFeeDescription: _feeNote.text.trim(),
      ),
    );
  }

  Widget _percentField(String label, TextEditingController controller) =>
      Expanded(
        child: AppLabeledField(
          label: label,
          child: AppTextField(
            controller: controller,
            hint: '0',
            keyboard: ttMoneyKeyboard,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.edit_outlined,
      caption: _invoice.title,
      title: 'Изменить черновик',
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TtDateField(
                label: 'Дата счёта',
                value: _issue,
                onChanged: (date) => setState(() {
                  _issue = date;
                  if (_due.compareTo(date) < 0) _due = date;
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TtDateField(
                label: 'Срок оплаты',
                value: _due,
                first: _issue,
                onChanged: (date) => setState(() => _due = date),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: AppHint(
            'На оплату: ${ttPlural(ttCalendarDays(_issue, _due), 'день', 'дня', 'дней')}',
          ),
        ),
        Row(
          children: [
            _percentField('Налог, %', _tax),
            const SizedBox(width: 10),
            _percentField('Налог 2, %', _tax2),
            const SizedBox(width: 10),
            _percentField('Скидка, %', _discount),
          ],
        ),
        AppLabeledField(
          label: 'Фиксированная сумма к часам, ${_invoice.currency}',
          child: AppTextField(
            controller: _feeAmount,
            hint: 'Пусто — без суммы',
            keyboard: ttMoneyKeyboard,
          ),
        ),
        AppLabeledField(
          label: 'Описание фиксированной суммы',
          child: AppTextField(
            controller: _feeNote,
            hint: ttExtraFeeDefaultDescription,
            maxLength: 500,
          ),
        ),
        AppLabeledField(
          label: 'Примечание для партнёра',
          child: AppTextField(
            controller: _clientNote,
            hint: 'Необязательно',
            lines: 2,
          ),
        ),
        AppLabeledField(
          label: 'Внутреннее примечание',
          child: AppTextField(
            controller: _internalNote,
            hint: 'Необязательно',
            lines: 2,
          ),
        ),
        if (_error case final text?) AppErrorBanner(text),
      ],
    ),
    footer: AppSheetFooterButtons(primaryLabel: 'Сохранить', onPrimary: _save),
  );
}

Future<({double? amount})?> askTtCommission(
  BuildContext context, {
  required String title,
  required String currency,
  required double current,
}) async {
  while (true) {
    final text = await showAppTextPromptSheet(
      context: context,
      caption: title,
      title: 'Банк комиссия, $currency',
      message:
          'Комиссия уменьшает остаток по счёту. '
          'Оставьте поле пустым, чтобы её убрать.',
      icon: Icons.account_balance_outlined,
      hint: '0.00',
      confirmLabel: 'Сохранить',
      initialValue: ttMoneyInput(current),
      minLines: 1,
      maxLines: 1,
      maxLength: 20,
    );
    if (text == null) return null;
    if (text.isEmpty) return (amount: null);
    final amount = ttParseMoney(text);
    if (amount != null && amount >= 0) return (amount: amount);
    if (!context.mounted) return null;
    context.showAppMessage('Введите сумму числом, например 12.50');
  }
}
