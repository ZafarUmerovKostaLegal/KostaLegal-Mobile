import 'package:equatable/equatable.dart';

import 'tt_invoice_document.dart';

enum InvoiceFileFormat { pdf, word }

class InvoicePrintOptions extends Equatable {
  const InvoicePrintOptions({
    this.parts = const {
      InvoicePart.letter,
      InvoicePart.report,
      InvoicePart.invoice,
    },
    this.russian,
    this.initiators = false,
    this.bankId = '',
  });

  factory InvoicePrintOptions.saved(TtInvoiceDocument? document) {
    final parts = document?.parts ?? const {};
    return InvoicePrintOptions(
      parts: parts.isEmpty ? InvoicePart.values.toSet() : parts,
      initiators: document?.initiators ?? false,
    );
  }

  final Set<InvoicePart> parts;
  final bool? russian;
  final bool initiators;
  final String bankId;

  InvoicePrintOptions copyWith({
    Set<InvoicePart>? parts,
    bool? russian,
    bool? initiators,
    String? bankId,
  }) => InvoicePrintOptions(
    parts: parts ?? this.parts,
    russian: russian ?? this.russian,
    initiators: initiators ?? this.initiators,
    bankId: bankId ?? this.bankId,
  );

  @override
  List<Object?> get props => [parts, russian, initiators, bankId];
}
