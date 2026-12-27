import 'dart:isolate';

import 'package:flutter/services.dart';

import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/entities/tt_firm_bank.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_firm_banks_repository.dart';
import '../../domain/repositories/tt_invoice_printer.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_invoice_print.dart';
import 'tt_invoice_pdf.dart';

class TtInvoicePrinterImpl implements TtInvoicePrinter {
  TtInvoicePrinterImpl({
    required this.projects,
    required this.banks,
    AssetBundle? assets,
  }) : _assets = assets ?? rootBundle;

  final TtProjectsRepository projects;
  final TtFirmBanksRepository banks;
  final AssetBundle _assets;

  @override
  Future<TtReportFile> invoice(TtInvoice invoice) async {
    final (client, (project, bank)) = await ttBoth(
      _client(invoice.clientId),
      ttBoth(_project(invoice), _bank(invoice)),
    );
    final page = invoicePageText(
      invoice,
      clientName: client.name,
      clientAddress: client.address,
      projectName: project.name,
      russianRecords: project.russian,
      bank: bank,
    );
    final number = invoice.number.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    return TtReportFile(
      name: number.isEmpty ? 'Invoice.pdf' : 'Invoice_$number.pdf',
      bytes: await _build(page, invoice.document?.combined),
    );
  }

  @override
  Future<TtReportFile> report(CombinedReport report) async => TtReportFile(
    name: 'Combined_report.pdf',
    bytes: await _build(null, report),
  );

  Future<({String name, String address})> _client(String id) async {
    for (final client in await projects.clients()) {
      if (client.id == id) {
        return (name: client.name, address: client.details.address);
      }
    }
    return (name: '', address: '');
  }

  Future<({String name, bool russian})> _project(TtInvoice invoice) async {
    if (invoice.projectId.isEmpty) return (name: '', russian: false);
    final project = await projects.project(invoice.clientId, invoice.projectId);
    return (name: project.name, russian: project.russianRecords);
  }

  Future<FirmBank?> _bank(TtInvoice invoice) async =>
      savesOwnBank(invoice.document)
      ? null
      : firmBankFor(invoice.currency, await banks.list());

  Future<Uint8List> _build(
    InvoicePageText? page,
    CombinedReport? report,
  ) async {
    final regular = await _assets.load('assets/fonts/Montserrat-Regular.ttf');
    final bold = await _assets.load('assets/fonts/Montserrat-Bold.ttf');
    final logo = await _assets.load('assets/icons/letterhead.png');
    final assets = (
      regular: regular,
      bold: bold,
      logo: logo.buffer.asUint8List(logo.offsetInBytes, logo.lengthInBytes),
    );
    return Isolate.run(
      () => buildInvoicePdf(assets, page: page, report: report),
    );
  }
}
