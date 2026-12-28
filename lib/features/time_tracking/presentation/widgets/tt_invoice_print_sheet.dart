import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_firm_bank.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_invoice_document.dart';
import '../../domain/entities/tt_invoice_print_options.dart';
import '../../domain/repositories/tt_invoice_printer.dart';
import '../../domain/tt_invoice_print.dart';

typedef InvoicePrintChoice = ({
  InvoicePrintOptions options,
  InvoiceFileFormat format,
});

Future<InvoicePrintChoice?> showTtInvoicePrintSheet(
  BuildContext context, {
  required TtInvoice invoice,
  required TtInvoicePrinter printer,
}) => showAppSheet<InvoicePrintChoice>(
  context: context,
  builder: (_) => _PrintSheet(invoice: invoice, printer: printer),
);

class _PrintSheet extends StatefulWidget {
  const _PrintSheet({required this.invoice, required this.printer});

  final TtInvoice invoice;
  final TtInvoicePrinter printer;

  @override
  State<_PrintSheet> createState() => _PrintSheetState();
}

class _PrintSheetState extends State<_PrintSheet> {
  late var _options = InvoicePrintOptions.saved(widget.invoice.document);
  late final Future<List<FirmBank>> _banks = savesOwnBank(document)
      ? Future.value(const [])
      : widget.printer.firmBanks().catchError((_) => const <FirmBank>[]);

  TtInvoiceDocument? get document => widget.invoice.document;

  void _part(InvoicePart part, bool on) => setState(
    () => _options = _options.copyWith(
      parts: on ? {..._options.parts, part} : _options.parts.difference({part}),
    ),
  );

  void _done(InvoiceFileFormat format) =>
      Navigator.of(context).pop((options: _options, format: format));

  Widget _switch(String title, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile.adaptive(
        value: value,
        onChanged: onChanged,
        contentPadding: EdgeInsets.zero,
        title: Text(title),
      );

  @override
  Widget build(BuildContext context) {
    final manual = document?.manual ?? false;
    final combined = document?.combined != null;
    final ready = _options.parts.isNotEmpty;
    return AppSheetLayout(
      header: const AppSheetHeader(title: 'Состав документа'),
      footer: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: ready ? () => _done(InvoiceFileFormat.word) : null,
              style: appButtonStyle,
              child: const Text('Word'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: ready ? () => _done(InvoiceFileFormat.pdf) : null,
              style: appButtonStyle,
              child: const Text('PDF'),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final part in InvoicePart.values)
            _switch(
              part == InvoicePart.report && combined
                  ? 'Общий отчёт'
                  : part.label,
              _options.parts.contains(part),
              (on) => _part(part, on),
            ),
          if (!combined && _options.parts.contains(InvoicePart.report))
            _switch(
              'Имя инициатора отдельной колонкой',
              _options.initiators,
              (on) =>
                  setState(() => _options = _options.copyWith(initiators: on)),
            ),
          if (!manual) ...[
            const AppSectionTitle('Язык'),
            const SizedBox(height: 8),
            AppSegmentedControl<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Как в проекте')),
                ButtonSegment(value: 1, label: Text('English')),
                ButtonSegment(value: 2, label: Text('Русский')),
              ],
              selected: {
                switch (_options.russian) {
                  null => 0,
                  false => 1,
                  true => 2,
                },
              },
              showSelectedIcon: false,
              onSelectionChanged: (value) => setState(
                () => _options = InvoicePrintOptions(
                  parts: _options.parts,
                  initiators: _options.initiators,
                  bankId: _options.bankId,
                  russian: switch (value.first) {
                    0 => null,
                    1 => false,
                    _ => true,
                  },
                ),
              ),
            ),
          ],
          if (_options.parts.contains(InvoicePart.invoice))
            FutureBuilder(
              future: _banks,
              builder: (context, snapshot) {
                final banks = snapshot.data ?? const <FirmBank>[];
                if (banks.length < 2) return const SizedBox.shrink();
                final auto = firmBankFor(widget.invoice.currency, banks);
                final chosen = _options.bankId.isEmpty
                    ? auto?.id
                    : _options.bankId;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    const AppSectionTitle('Реквизиты фирмы'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final bank in banks)
                          ChoiceChip(
                            label: Text(bank.label),
                            selected: bank.id == chosen,
                            onSelected: (_) => setState(
                              () =>
                                  _options = _options.copyWith(bankId: bank.id),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          if (manual) ...[
            const SizedBox(height: 6),
            const AppHint('Тексты взяты из документа, сохранённого в вебе'),
          ],
        ],
      ),
    );
  }
}
