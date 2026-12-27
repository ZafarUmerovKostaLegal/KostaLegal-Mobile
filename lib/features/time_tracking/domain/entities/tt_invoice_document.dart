import 'package:equatable/equatable.dart';

import 'tt_combined_invoice.dart';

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
  ];
}
