import 'package:equatable/equatable.dart';

import 'tt_combined_invoice.dart';
import 'tt_time_report.dart';

enum InvoicePart {
  letter('Сопроводительное письмо'),
  report('Отчёт о времени'),
  invoice('Счёт');

  const InvoicePart(this.label);

  final String label;
}

class InvoiceServiceLine extends Equatable {
  const InvoiceServiceLine(this.description, this.amount);

  final String description;
  final String amount;

  @override
  List<Object?> get props => [description, amount];
}

class TtInvoiceDocument extends Equatable {
  const TtInvoiceDocument({
    this.manual = false,
    this.legal = const {},
    this.services = const [],
    this.withoutDisclaimer = false,
    this.russian,
    this.company = '',
    this.address = const [],
    this.period = '',
    this.combined,
    this.cover = const {},
    this.timeReport,
    this.initiators = false,
    this.parts = const {},
  });

  final bool manual;
  final Map<String, String> legal;
  final List<InvoiceServiceLine> services;
  final bool withoutDisclaimer;
  final bool? russian;
  final String company;
  final List<String> address;
  final String period;
  final CombinedReport? combined;
  final Map<String, String> cover;
  final TimeReport? timeReport;
  final bool initiators;
  final Set<InvoicePart> parts;

  @override
  List<Object?> get props => [
    manual,
    legal,
    services,
    withoutDisclaimer,
    russian,
    company,
    address,
    period,
    combined,
    cover,
    timeReport,
    initiators,
    parts,
  ];
}
