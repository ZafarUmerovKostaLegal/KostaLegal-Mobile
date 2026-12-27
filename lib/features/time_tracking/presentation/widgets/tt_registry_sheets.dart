import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../accounting/domain/invoice_registry.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_report_period.dart';
import '../tt_invoice_ui.dart';

Future<String?> pickTtRegistryStatus(
  BuildContext context, {
  required String client,
  required String current,
  required List<String> options,
}) => showAppActionSheet<String>(
  context: context,
  icon: Icons.flag_outlined,
  caption: client,
  title: 'Статус счёта',
  actions: [
    for (final status in options)
      AppSheetActionItem(
        value: status,
        icon: Icons.circle_outlined,
        label: status,
        selected: status == normalizeRegistryStatus(current),
      ),
  ],
);

typedef TtClientNameChoice = ({String name, bool everywhere});

Future<TtClientNameChoice?> showTtClientNameSheet(
  BuildContext context, {
  required RegistryRow row,
  required int sameCount,
}) => showAppSheet<TtClientNameChoice>(
  context: context,
  builder: (_) => _ClientNameSheet(row: row, sameCount: sameCount),
);

class _ClientNameSheet extends StatefulWidget {
  const _ClientNameSheet({required this.row, required this.sameCount});

  final RegistryRow row;
  final int sameCount;

  @override
  State<_ClientNameSheet> createState() => _ClientNameSheetState();
}

class _ClientNameSheetState extends State<_ClientNameSheet> {
  late final String _current = (widget.row['billedTo'] ?? '').trim();
  late final String _original = (widget.row['billedToOriginal'] ?? '').trim();
  late final _name = TextEditingController(text: _current);
  late bool _everywhere = widget.sameCount > 1;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _close(String name) =>
      Navigator.of(context).pop((name: name, everywhere: _everywhere));

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty || name == _current) {
      Navigator.of(context).pop();
      return;
    }
    _close(name == _original ? '' : name);
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: const AppSheetHeader(
      icon: Icons.business_outlined,
      caption: 'Реестр',
      title: 'Название клиента',
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          controller: _name,
          hint: 'Название в реестре',
          maxLength: 300,
        ),
        const SizedBox(height: 10),
        const AppHint(
          'Меняется только реестр. В самом счёте и в карточке клиента '
          'название останется прежним.',
        ),
        if (widget.sameCount > 1)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _everywhere,
            onChanged: (value) => setState(() => _everywhere = value),
            title: Text(
              'Заменить во всех строках «$_current» (${widget.sameCount})',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        if (_original.isNotEmpty)
          AppSheetAction(
            icon: Icons.undo_rounded,
            label: 'Вернуть название из счёта',
            hint: _original,
            onTap: () => _close(''),
          ),
        const SizedBox(height: 6),
      ],
    ),
    footer: AppSheetFooterButtons(primaryLabel: 'Сохранить', onPrimary: _save),
  );
}

Future<RegistryRow?> showTtRegistryRowForm(
  BuildContext context, {
  RegistryRow? row,
  required List<String> statuses,
}) => showAppSheet<RegistryRow>(
  context: context,
  enableDrag: false,
  builder: (_) => _RowForm(row: row, statuses: statuses),
);

class _RowForm extends StatefulWidget {
  const _RowForm({required this.row, required this.statuses});

  final RegistryRow? row;
  final List<String> statuses;

  @override
  State<_RowForm> createState() => _RowFormState();
}

const _moneyKeys = {'amount', 'balance'};
const _dateKeys = {'issueDate', 'dueOrPayment'};

class _RowFormState extends State<_RowForm> {
  late final RegistryRow _source =
      widget.row ?? const {'currency': 'USD', 'statusNote': 'Черновик'};
  late final _columns = [
    for (final c in registryColumnsFor(registryManualYear))
      if (c.key != registryUsdColumn) c,
  ];
  late final Map<String, TextEditingController> _fields = {
    for (final c in _columns)
      c.key: TextEditingController(text: _source[c.key] ?? ''),
  };
  String? _error;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  void _save() {
    for (final key in _moneyKeys) {
      final text = _fields[key]!.text.trim();
      if (text.isEmpty || text == (_source[key] ?? '').trim()) continue;
      if (parseRegistryAmount(text) == null) {
        setState(() => _error = 'Сумму введите числом, например 1 250.50');
        return;
      }
    }
    final values = {
      for (final MapEntry(:key, :value) in _fields.entries)
        key: value.text.trim(),
    };
    if (widget.row == null) {
      if ((values['billedTo'] ?? '').isEmpty) {
        setState(() => _error = 'Укажите, кому выставлен счёт');
        return;
      }
      Navigator.of(context).pop(values);
      return;
    }
    Navigator.of(context).pop({
      for (final MapEntry(:key, :value) in values.entries)
        if (value != (_source[key] ?? '').trim()) key: value,
    });
  }

  Future<void> _pickDate(TextEditingController field) async {
    final known = parseRegistryDay(field.text);
    final picked = await pickTtDate(context, initial: known?.iso ?? '');
    final day = picked == null ? null : ttParseIsoDate(picked);
    if (day == null) return;
    field.text = RegistryDay(day.year, day.month, day.day).ru;
  }

  Widget _field(RegistryColumn column) {
    final field = _fields[column.key]!;
    final child = switch (column.key) {
      'statusNote' => ListenableBuilder(
        listenable: field,
        builder: (context, _) => AppPickerField(
          value: field.text.isEmpty
              ? null
              : normalizeRegistryStatus(field.text),
          placeholder: 'Без статуса',
          onTap: () async {
            final picked = await pickTtRegistryStatus(
              context,
              client: 'Строка реестра',
              current: field.text,
              options: widget.statuses,
            );
            if (picked != null) field.text = picked;
          },
        ),
      ),
      'currency' => ListenableBuilder(
        listenable: field,
        builder: (context, _) => AppPickerField(
          value: field.text.isEmpty ? null : field.text,
          placeholder: 'Выберите валюту',
          onTap: () async {
            final picked = await pickTtCurrency(context, field.text);
            if (picked != null) field.text = picked;
          },
        ),
      ),
      _ => AppTextField(
        controller: field,
        hint: '',
        lines: column.key == 'details' ? 2 : 1,
        keyboard: _moneyKeys.contains(column.key) ? ttMoneyKeyboard : null,
        suffix: _dateKeys.contains(column.key)
            ? IconButton(
                onPressed: () => _pickDate(field),
                tooltip: 'Выбрать дату',
                icon: const AppIcon(Icons.calendar_today_outlined, size: 19),
              )
            : null,
      ),
    };
    return AppLabeledField(label: column.label, child: child);
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.table_rows_outlined,
      caption: registrySheetName(registryManualYear),
      title: widget.row == null ? 'Новая строка' : 'Изменить строку',
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final column in _columns) _field(column),
        if (_error case final text?) AppErrorBanner(text),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: widget.row == null ? 'Добавить' : 'Сохранить',
      onPrimary: _save,
    ),
  );
}

Future<String?> pickTtCurrency(BuildContext context, String current) =>
    showAppActionSheet<String>(
      context: context,
      icon: Icons.currency_exchange_rounded,
      caption: 'Счёт',
      title: 'Валюта',
      actions: [
        for (final code in {
          ...ttInvoiceCurrencies,
          if (current.isNotEmpty) current,
        })
          AppSheetActionItem(
            value: code,
            icon: Icons.payments_outlined,
            label: code,
            selected: code == current,
          ),
      ],
    );
