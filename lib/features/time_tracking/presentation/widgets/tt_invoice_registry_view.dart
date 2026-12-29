import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../accounting/domain/accounting_repository.dart';
import '../../../accounting/domain/invoice_registry.dart';
import '../../../accounting/presentation/bloc/invoice_registry_cubit.dart';
import '../../../accounting/presentation/pages/invoice_registry_page.dart';
import '../../../accounting/presentation/widgets/registry_row_card.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../bloc/tt_registry_edit_cubit.dart';
import 'tt_invoice_sheets.dart';
import 'tt_registry_sheets.dart';

enum _RowAction {
  open,
  edit,
  status,
  amount,
  paid,
  commission,
  client,
  partnerNote,
  internalNote,
}

class TtInvoiceRegistryView extends StatefulWidget {
  const TtInvoiceRegistryView({
    super.key,
    required this.invoices,
    required this.registry,
    required this.sections,
    required this.onOpenInvoice,
  });

  final TtInvoicesRepository invoices;
  final AccountingRepository registry;
  final Widget sections;
  final Future<void> Function(String id) onOpenInvoice;

  @override
  State<TtInvoiceRegistryView> createState() => _TtInvoiceRegistryViewState();
}

class _TtInvoiceRegistryViewState extends State<TtInvoiceRegistryView> {
  late final _sheet = InvoiceRegistryCubit(repository: widget.registry);
  late final _edit = TtRegistryEditCubit(
    invoices: widget.invoices,
    registry: widget.registry,
  );

  @override
  void dispose() {
    unawaited(_sheet.close());
    unawaited(_edit.close());
    super.dispose();
  }

  static String _client(RegistryRow row) {
    final name = (row['billedTo'] ?? '').trim();
    return name.isEmpty ? 'Клиент не указан' : name;
  }

  static String _number(RegistryRow row) {
    final number = (row['clientNumber'] ?? '').trim();
    return number.isEmpty ? 'Этот счёт' : number;
  }

  static List<AppSheetActionItem<_RowAction>> _actions(String year) => [
    if (year == registrySystemYear) ...const [
      AppSheetActionItem(
        value: _RowAction.open,
        icon: Icons.open_in_new_rounded,
        label: 'Открыть счёт',
        emphasize: true,
      ),
      AppSheetActionItem(
        value: _RowAction.status,
        icon: Icons.flag_outlined,
        label: 'Сменить статус',
      ),
      AppSheetActionItem(
        value: _RowAction.amount,
        icon: Icons.edit_outlined,
        label: 'Изменить сумму счёта',
      ),
      AppSheetActionItem(
        value: _RowAction.paid,
        icon: Icons.payments_outlined,
        label: 'Фактическая оплата',
      ),
      AppSheetActionItem(
        value: _RowAction.commission,
        icon: Icons.account_balance_outlined,
        label: 'Банк комиссия',
      ),
      AppSheetActionItem(
        value: _RowAction.client,
        icon: Icons.business_outlined,
        label: 'Название клиента',
      ),
      AppSheetActionItem(
        value: _RowAction.partnerNote,
        icon: Icons.sticky_note_2_outlined,
        label: 'Примечание для партнёра',
      ),
      AppSheetActionItem(
        value: _RowAction.internalNote,
        icon: Icons.lock_outline_rounded,
        label: 'Внутреннее примечание',
      ),
    ] else ...const [
      AppSheetActionItem(
        value: _RowAction.edit,
        icon: Icons.edit_outlined,
        label: 'Изменить строку',
        emphasize: true,
      ),
      AppSheetActionItem(
        value: _RowAction.status,
        icon: Icons.flag_outlined,
        label: 'Сменить статус',
      ),
    ],
  ];

  Future<void> _tap(
    String year,
    RegistryRow row,
    List<RegistryColumn> columns,
  ) async {
    final action = await showRegistryRowSheet<_RowAction>(
      context,
      year: year,
      row: row,
      columns: columns,
      actions: registryRowEditable(year, row) ? _actions(year) : const [],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _RowAction.open:
        await widget.onOpenInvoice(registryInvoiceId(row));
        if (mounted) unawaited(_sheet.refresh());
      case _RowAction.edit:
        await _editRow(row);
      case _RowAction.status:
        await _status(year, row);
      case _RowAction.amount:
        await _amount(row);
      case _RowAction.paid:
        await _paid(row);
      case _RowAction.commission:
        await _commission(row);
      case _RowAction.client:
        await _clientName(row);
      case _RowAction.partnerNote:
        await _note(row, internal: false);
      case _RowAction.internalNote:
        await _note(row, internal: true);
    }
  }

  Future<void> _status(String year, RegistryRow row) async {
    final current = normalizeRegistryStatus(row['statusNote'] ?? '');
    final next = await pickTtRegistryStatus(
      context,
      client: _client(row),
      current: current,
      options: registryStatusOptions(year, _sheet.state.rows),
    );
    if (next == null || next == current || !mounted) return;
    if (year == registrySystemYear) {
      final ok = await showAppConfirmSheet(
        context: context,
        icon: Icons.flag_outlined,
        caption: _client(row),
        title: 'Сменить статус счёта?',
        message:
            '${_number(row)}: '
            '«${current.isEmpty ? 'Без статуса' : current}» станет «$next».',
        confirmLabel: 'Сменить',
      );
      if (!ok) return;
    }
    await _edit.setStatus(year, row, next);
  }

  Future<void> _amount(RegistryRow row) async {
    final current = parseRegistryAmount(row['amount'] ?? '') ?? 0;
    final text = await showAppTextPromptSheet(
      context: context,
      caption: _client(row),
      title: 'Сумма счёта',
      icon: Icons.edit_outlined,
      hint: '0.00',
      confirmLabel: 'Далее',
      initialValue: formatRegistryAmount(current),
      required: true,
      minLines: 1,
      maxLines: 1,
      maxLength: 24,
    );
    if (text == null || !mounted) return;
    final change = registryAmountChange(row, text);
    if (change.problem case final problem?) {
      context.showAppMessage(problem);
      return;
    }
    if ((change.to - change.from).abs() < 0.005) return;
    final currency = registryCurrencyCode(row['currency'] ?? '');
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.edit_outlined,
      caption: _client(row),
      title: 'Изменить сумму счёта?',
      message:
          'Счёт ${_number(row)}: было '
          '${formatRegistryAmount(change.from)} $currency, станет '
          '${formatRegistryAmount(change.to)} $currency. Остаток и статус '
          'оплаты пересчитаются. PDF останется прежним, его нужно заменить '
          'в карточке счёта.',
      confirmLabel: 'Изменить сумму',
    );
    if (ok) await _edit.saveAmount(row, change.to);
  }

  Future<void> _paid(RegistryRow row) async {
    final current = parseRegistryAmount(row['advanceFee'] ?? '') ?? 0;
    final text = await showAppTextPromptSheet(
      context: context,
      caption: _client(row),
      title: 'Фактическая оплата',
      message:
          'Введите, сколько оплачено всего. '
          'Разница запишется в счёт отдельным платежом.',
      icon: Icons.payments_outlined,
      hint: '0.00',
      confirmLabel: 'Далее',
      initialValue: current == 0 ? '' : formatRegistryAmount(current),
      required: true,
      minLines: 1,
      maxLines: 1,
      maxLength: 24,
    );
    if (text == null || !mounted) return;
    final change = registryPaidChange(row, text);
    if (change.problem case final problem?) {
      context.showAppMessage(problem);
      return;
    }
    if (change.delta == 0) return;
    final currency = registryCurrencyCode(row['currency'] ?? '');
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.payments_outlined,
      caption: _client(row),
      title: 'Записать оплату?',
      message:
          'Счёт ${_number(row)}: оплачено было '
          '${formatRegistryAmount(change.from)}, станет '
          '${formatRegistryAmount(change.to)}. Будет записана оплата на '
          '${formatRegistryAmount(change.delta)} $currency, '
          'остаток и статус пересчитаются.',
      confirmLabel: 'Записать',
    );
    if (ok) await _edit.pay(row, change.delta);
  }

  Future<void> _commission(RegistryRow row) async {
    final result = await askTtCommission(
      context,
      title: _client(row),
      currency: registryCurrencyCode(row['currency'] ?? ''),
      current: parseRegistryAmount(row['bankCommission'] ?? '') ?? 0,
    );
    if (result != null) await _edit.saveCommission(row, result.amount);
  }

  Future<void> _clientName(RegistryRow row) async {
    final same = registrySameClientInvoices(_sheet.state.rows, row);
    final choice = await showTtClientNameSheet(
      context,
      row: row,
      sameCount: same.length,
    );
    if (choice == null) return;
    await _edit.saveClientName(
      choice.everywhere ? same : [registryInvoiceId(row)],
      choice.name,
    );
  }

  Future<void> _note(RegistryRow row, {required bool internal}) async {
    final current = row[internal ? 'details' : 'partnerNote'] ?? '';
    final text = await showAppTextPromptSheet(
      context: context,
      caption: _client(row),
      title: internal ? 'Внутреннее примечание' : 'Примечание для партнёра',
      hint: 'Текст примечания',
      confirmLabel: 'Сохранить',
      initialValue: current,
    );
    if (text == null || text == current.trim()) return;
    await _edit.saveNote(row, text, internal: internal);
  }

  Future<void> _editRow(RegistryRow row) async {
    final changes = await showTtRegistryRowForm(
      context,
      row: row,
      statuses: registryStatusOptions(registryManualYear, _sheet.state.rows),
    );
    if (changes == null || changes.isEmpty) return;
    await _edit.patchRow(row['id'] ?? '', changes);
  }

  Future<void> _add() async {
    final row = await showTtRegistryRowForm(
      context,
      statuses: registryStatusOptions(registryManualYear, _sheet.state.rows),
    );
    if (row != null) await _edit.createRow(row);
  }

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<TtRegistryEditCubit, TtRegistryEditState>(
        bloc: _edit,
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: (context, state) => context.showAppMessage(state.message!),
      ),
      BlocListener<TtRegistryEditCubit, TtRegistryEditState>(
        bloc: _edit,
        listenWhen: (a, b) => a.changes != b.changes,
        listener: (_, _) => unawaited(_sheet.refresh()),
      ),
    ],
    child: BlocProvider.value(
      value: _sheet,
      child: Column(
        children: [
          BlocBuilder<TtRegistryEditCubit, TtRegistryEditState>(
            bloc: _edit,
            builder: (_, state) => SizedBox(
              height: 2,
              child: state.busy
                  ? const LinearProgressIndicator(minHeight: 2)
                  : null,
            ),
          ),
          Expanded(
            child: InvoiceRegistryPage(
              sections: widget.sections,
              onRowTap: _tap,
              onAddRow: _add,
            ),
          ),
        ],
      ),
    ),
  );
}
