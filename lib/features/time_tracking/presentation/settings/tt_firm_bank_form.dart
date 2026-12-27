import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_firm_bank.dart';
import '../widgets/tt_client_form.dart';

Future<bool> showFirmBankForm(
  BuildContext context, {
  FirmBank? initial,
  required bool first,
  required Future<String?> Function(FirmBank bank) onSave,
}) async =>
    await showAppSheet<bool>(
      context: context,
      expand: true,
      builder: (_) =>
          _FirmBankForm(initial: initial, first: first, onSave: onSave),
    ) ??
    false;

class _FirmBankForm extends StatefulWidget {
  const _FirmBankForm({
    required this.initial,
    required this.first,
    required this.onSave,
  });

  final FirmBank? initial;
  final bool first;
  final Future<String?> Function(FirmBank bank) onSave;

  @override
  State<_FirmBankForm> createState() => _FirmBankFormState();
}

class _FirmBankFormState extends State<_FirmBankForm> {
  static const _main = [
    FirmBankField.title,
    FirmBankField.recipientName,
    FirmBankField.legalAddress,
    FirmBankField.tin,
    FirmBankField.oked,
    FirmBankField.accountNumber,
  ];

  late final _fields = {
    for (final field in FirmBankField.values)
      field: TextEditingController(text: widget.initial?[field]),
  };
  late String _currency = widget.initial?.currency ?? 'EUR';
  late final _locked = widget.first || (widget.initial?.isDefault ?? false);
  late bool _default = _locked;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_fields.values.every((field) => field.text.trim().isEmpty)) {
      setState(() => _error = 'Заполните хотя бы одно поле');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSave(
      FirmBank(
        id: widget.initial?.id ?? '',
        isDefault: _default,
        currency: _currency,
        values: {
          for (final MapEntry(:key, :value) in _fields.entries)
            if (value.text.trim() case final text when text.isNotEmpty)
              key: text,
        },
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _pickCurrency() async {
    final picked = await pickCurrency(context, _currency);
    if (picked != null && mounted) setState(() => _currency = picked);
  }

  Widget _field(FirmBankField field) => AppLabeledField(
    label: field.label,
    child: AppTextField(
      key: ValueKey('bank-${field.name}'),
      controller: _fields[field]!,
      hint: field.hint,
      maxLength: field.maxLength,
      capitalize: false,
    ),
  );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: AppSheetHeader(
      icon: Icons.account_balance_outlined,
      title: widget.initial == null ? 'Новые реквизиты' : 'Изменить реквизиты',
      subtitle: 'Пустые поля в счёт не попадут',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final field in _main) _field(field),
        AppLabeledField(
          label: 'Валюта счёта',
          child: AppPickerField(
            value: _currency,
            placeholder: '',
            onTap: _pickCurrency,
          ),
        ),
        const AppSectionTitle('Банк'),
        for (final field in FirmBankField.values)
          if (!_main.contains(field)) _field(field),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _default,
          onChanged: _locked
              ? null
              : (value) => setState(() => _default = value),
          title: const Text(
            'Использовать по умолчанию в счетах',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          subtitle: _locked
              ? AppHint(
                  widget.first
                      ? 'Первый комплект всегда основной'
                      : 'Чтобы сменить, сделайте основным другой комплект',
                )
              : null,
        ),
      ],
    ),
    footer: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppSheetFooterButtons(
          primaryLabel: widget.initial == null ? 'Добавить' : 'Сохранить',
          onPrimary: _save,
          busy: _busy,
        ),
      ],
    ),
  );
}
