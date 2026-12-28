import 'dart:isolate';

import 'package:flutter/services.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/entities/tt_firm_bank.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/entities/tt_invoice_document.dart';
import '../../domain/entities/tt_invoice_print_options.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_firm_banks_repository.dart';
import '../../domain/repositories/tt_invoice_printer.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../../domain/tt_invoice_letter.dart';
import '../../domain/tt_invoice_logic.dart';
import '../../domain/tt_invoice_print.dart';
import '../../domain/tt_time_report_logic.dart';
import 'tt_invoice_docx.dart';
import 'tt_invoice_pdf.dart';
import 'tt_report_tables.dart';

class TtInvoicePrinterImpl implements TtInvoicePrinter {
  TtInvoicePrinterImpl({
    required this.projects,
    required this.banks,
    required this.invoices,
    AssetBundle? assets,
  }) : _assets = assets ?? rootBundle;

  final TtProjectsRepository projects;
  final TtFirmBanksRepository banks;
  final TtInvoicesRepository invoices;
  final AssetBundle _assets;

  @override
  Future<List<FirmBank>> firmBanks() => banks.list();

  @override
  Future<TtReportFile> invoice(
    TtInvoice invoice, {
    InvoicePrintOptions? options,
    InvoiceFileFormat format = InvoiceFileFormat.pdf,
  }) async {
    final document = invoice.document;
    final chosen = options ?? InvoicePrintOptions.saved(document);
    final parts = chosen.parts;
    final reports =
        parts.contains(InvoicePart.report) && document?.combined == null;
    final live = reports && needsLiveReport(invoice);

    final (client, (project, (bank, (staff, dates)))) = await ttBoth(
      _client(invoice.clientId),
      ttBoth(
        _project(invoice),
        ttBoth(
          parts.contains(InvoicePart.invoice)
              ? _bank(invoice, chosen.bankId)
              : Future<FirmBank?>.value(),
          ttBoth(
            live || parts.contains(InvoicePart.letter)
                ? invoices.staff()
                : Future.value(const <CombinedStaff>[]),
            live
                ? _expenseDates(invoice)
                : Future.value(const <String, String>{}),
          ),
        ),
      ),
    );

    final name = client?.name ?? '';
    final address = client?.details.address ?? '';
    final records = project?.russianRecords ?? false;
    final russian = chosen.russian ?? document?.russian ?? records;

    final letter = parts.contains(InvoicePart.letter)
        ? invoiceLetter(
            invoice,
            clientName: name,
            clientAddress: address,
            contactName: client?.details.contactName ?? '',
            signatory: projectSignatory(project?.partnerIds ?? const {}, staff),
            russianRecords: records,
            russian: chosen.russian,
          )
        : null;
    final page = parts.contains(InvoicePart.invoice)
        ? invoicePageText(
            invoice,
            clientName: name,
            clientAddress: address,
            projectName: project?.name ?? '',
            russianRecords: records,
            russian: chosen.russian,
            bank: bank,
          )
        : null;
    final sections = <ReportSection>[];
    if (parts.contains(InvoicePart.report)) {
      if (document?.combined case final combined?) {
        sections.addAll(combinedSections(combined));
      } else {
        final report = invoiceTimeReport(
          invoice,
          staff: staff,
          expenseDates: dates,
          russian: russian,
        );
        final (from, to) = invoicePeriod(invoice);
        if (!report.isEmpty) {
          sections.add(
            timeReportSection(
              report,
              title: timeReportTitle(
                report,
                period: printPeriod(from, to, russian: russian),
                russian: russian,
              ),
              russian: russian,
              initiators: chosen.initiators,
            ),
          );
        }
      }
    }
    if (letter == null && page == null && sections.isEmpty) {
      throw const ServerException('В счёте нет строк для отчёта о времени');
    }

    final number = invoice.number.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    final base = number.isEmpty ? 'Invoice' : 'Invoice_$number';
    final word = format == InvoiceFileFormat.word;
    return TtReportFile(
      name: word ? '$base.docx' : '$base.pdf',
      bytes: await _build(
        letter: letter,
        sections: sections,
        page: page,
        word: word,
      ),
    );
  }

  @override
  Future<TtReportFile> report(CombinedReport report) async => TtReportFile(
    name: 'Combined_report.pdf',
    bytes: await _build(sections: combinedSections(report)),
  );

  Future<ClientInfo?> _client(String id) async {
    for (final client in await projects.clients()) {
      if (client.id == id) return client;
    }
    return null;
  }

  Future<ProjectInfo?> _project(TtInvoice invoice) async =>
      invoice.projectId.isEmpty
      ? null
      : projects.project(invoice.clientId, invoice.projectId);

  Future<FirmBank?> _bank(TtInvoice invoice, String chosen) async {
    if (savesOwnBank(invoice.document)) return null;
    final all = await banks.list();
    return all.where((bank) => bank.id == chosen).firstOrNull ??
        firmBankFor(invoice.currency, all);
  }

  Future<Map<String, String>> _expenseDates(TtInvoice invoice) async {
    if (invoice.projectId.isEmpty ||
        !invoice.lines.any((line) => line.expenseId.isNotEmpty)) {
      return const {};
    }
    try {
      return await invoices.expenseDates(invoice.projectId);
    } on ServerException catch (e) {
      if (e.statusCode == 403) return const {};
      rethrow;
    }
  }

  Future<Uint8List> _image(String path) async {
    final data = await _assets.load(path);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<Uint8List> _build({
    InvoiceLetter? letter,
    List<ReportSection> sections = const [],
    InvoicePageText? page,
    bool word = false,
  }) async {
    final code = letter?.signatory.code ?? '';
    final signature = code.isEmpty
        ? null
        : await _image('assets/signatures/$code.png');
    final logo = await _image('assets/icons/letterhead.png');
    if (word) {
      return Isolate.run(
        () => buildInvoiceDocx(
          logo: logo,
          signature: signature,
          letter: letter,
          sections: sections,
          page: page,
        ),
      );
    }
    final assets = (
      regular: await _assets.load('assets/fonts/Montserrat-Regular.ttf'),
      bold: await _assets.load('assets/fonts/Montserrat-Bold.ttf'),
      logo: logo,
      signature: signature,
    );
    return Isolate.run(
      () => buildInvoicePdf(
        assets,
        letter: letter,
        sections: sections,
        page: page,
      ),
    );
  }
}
