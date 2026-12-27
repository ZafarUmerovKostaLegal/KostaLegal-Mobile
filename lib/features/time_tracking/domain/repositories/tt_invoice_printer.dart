import '../entities/tt_combined_invoice.dart';
import '../entities/tt_invoice.dart';
import '../entities/tt_report_models.dart';

abstract interface class TtInvoicePrinter {
  Future<TtReportFile> invoice(TtInvoice invoice);

  Future<TtReportFile> report(CombinedReport report);
}
