import '../entities/tt_combined_invoice.dart';
import '../entities/tt_firm_bank.dart';
import '../entities/tt_invoice.dart';
import '../entities/tt_invoice_print_options.dart';
import '../entities/tt_report_models.dart';

abstract interface class TtInvoicePrinter {
  Future<TtReportFile> invoice(
    TtInvoice invoice, {
    InvoicePrintOptions? options,
    InvoiceFileFormat format = InvoiceFileFormat.pdf,
  });

  Future<TtReportFile> report(CombinedReport report);

  Future<List<FirmBank>> firmBanks();
}
