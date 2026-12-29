import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/entities/tt_firm_bank.dart';
import '../../domain/repositories/tt_firm_banks_repository.dart';
import '../../time_tracking_composition.dart';
import '../bloc/tt_firm_banks_cubit.dart';
import '../tt_report_ui.dart';
import 'tt_firm_bank_form.dart';

enum _BankAction { edit, makeDefault, delete }

class TtFirmBanksPanel extends StatefulWidget {
  const TtFirmBanksPanel({super.key, required this.canManage, this.repository});

  final bool canManage;
  final TtFirmBanksRepository? repository;

  @override
  State<TtFirmBanksPanel> createState() => _TtFirmBanksPanelState();
}

class _TtFirmBanksPanelState extends State<TtFirmBanksPanel> {
  late final _cubit = TtFirmBanksCubit(
    widget.repository ?? TimeTrackingRouteDependencies.of(context).firmBanks!,
  )..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _say(String text) {
    if (mounted) context.showAppMessage(text);
  }

  Future<void> _edit([FirmBank? bank]) async {
    final saved = await showFirmBankForm(
      context,
      initial: bank,
      first: _cubit.state.banks.isEmpty,
      onSave: _cubit.save,
    );
    if (saved)
      _say(bank == null ? 'Реквизиты добавлены' : 'Реквизиты сохранены');
  }

  Future<void> _run(Future<String?> Function() action, String done) async =>
      _say(await action() ?? done);

  Future<void> _menu(FirmBank bank) async {
    final action = await showAppActionSheet<_BankAction>(
      context: context,
      icon: Icons.account_balance_outlined,
      title: bank.label,
      caption: 'Реквизиты',
      actions: [
        const AppSheetActionItem(
          value: _BankAction.edit,
          icon: Icons.edit_outlined,
          label: 'Изменить',
        ),
        if (!bank.isDefault)
          const AppSheetActionItem(
            value: _BankAction.makeDefault,
            icon: Icons.star_border_rounded,
            label: 'Сделать основным',
          ),
        const AppSheetActionItem(
          value: _BankAction.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          danger: true,
          separated: true,
        ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _BankAction.edit:
        await _edit(bank);
      case _BankAction.makeDefault:
        await _run(
          () => _cubit.setDefault(bank.id),
          'Вариант по умолчанию обновлён',
        );
      case _BankAction.delete:
        final ok = await showAppConfirmSheet(
          context: context,
          icon: Icons.delete_outline_rounded,
          caption: bank.label,
          title: 'Удалить реквизиты?',
          message:
              'Они перестанут подставляться в новые счета. Уже выставленные '
              'счета не изменятся.',
          confirmLabel: 'Удалить',
          danger: true,
        );
        if (ok && mounted) {
          await _run(() => _cubit.delete(bank.id), 'Реквизиты удалены');
        }
      case null:
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TtFirmBanksCubit, TtFirmBanksState>(
        bloc: _cubit,
        builder: (context, state) => RefreshIndicator.adaptive(
          onRefresh: _cubit.load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: AppHint(
                      'В счёт подставляются реквизиты в валюте счёта, а если '
                      'таких нет — основные.',
                    ),
                  ),
                  if (widget.canManage) ...[
                    const SizedBox(width: 8),
                    AppToolButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Добавить реквизиты',
                      filled: true,
                      onPressed:
                          state.busy || (state.loading && state.banks.isEmpty)
                          ? null
                          : _edit,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              if (state.error case final error?)
                TtReportFailure(text: error, onRetry: _cubit.load)
              else if (state.loading && state.banks.isEmpty)
                const TtLoadingBlock()
              else if (state.banks.isEmpty)
                const AppEmptyState(
                  icon: Icons.account_balance_outlined,
                  title: 'Реквизитов пока нет',
                  text:
                      'Добавьте счёт фирмы, чтобы он попадал в печатную форму',
                ),
              for (final bank in state.banks)
                Padding(
                  key: ValueKey(bank.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _BankCard(
                    bank: bank,
                    onMore: widget.canManage && !state.busy
                        ? () => _menu(bank)
                        : null,
                  ),
                ),
            ],
          ),
        ),
      );
}

class _BankCard extends StatelessWidget {
  const _BankCard({required this.bank, required this.onMore});

  final FirmBank bank;
  final VoidCallback? onMore;

  static const _shown = [
    (FirmBankField.recipientName, 'Получатель'),
    (FirmBankField.bankName, 'Банк'),
    (FirmBankField.bankAddress, 'Адрес банка'),
    (FirmBankField.accountNumber, 'Счёт'),
    (FirmBankField.bankCode, 'МФО'),
    (FirmBankField.swift, 'SWIFT'),
    (FirmBankField.tin, 'ИНН'),
  ];

  @override
  Widget build(BuildContext context) => AdminCard(
    onTap: onMore,
    padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(bank.label, style: adminTitleStyle(context)),
                  AppTag(label: bank.currency, color: ttReportBlue),
                  if (bank.isDefault)
                    const AppTag(
                      label: 'По умолчанию',
                      color: ttReportGreen,
                      icon: Icons.star_rounded,
                    ),
                ],
              ),
            ),
            if (onMore != null)
              IconButton(
                onPressed: onMore,
                tooltip: 'Действия',
                icon: const AppIcon(Icons.more_horiz_rounded),
              )
            else
              const SizedBox(height: 40),
          ],
        ),
        for (final (field, label) in _shown)
          if (bank[field].isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 8),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '$label: ', style: adminNoteStyle(context)),
                    TextSpan(text: bank[field]),
                  ],
                ),
                style: const TextStyle(fontSize: 13, height: 1.35),
              ),
            ),
      ],
    ),
  );
}
