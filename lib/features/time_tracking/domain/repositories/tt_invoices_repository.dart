import '../entities/tt_combined_invoice.dart';
import '../entities/tt_invoice.dart';
import '../entities/tt_report_models.dart';

abstract interface class TtInvoicesRepository {
  Future<TtInvoicePage> listDrafts(
    TtInvoiceFilters filters, {
    int limit = 50,
    int offset = 0,
  });

  Future<TtInvoiceDirectory> loadDirectory();

  Future<TtInvoice> getInvoice(String id);

  Future<TtInvoice> create(TtInvoiceDraft draft);

  Future<TtInvoice> createCombined(CombinedDraft draft);

  Future<void> saveCombinedReport(String id, CombinedReport report);

  Future<List<CombinedStaff>> staff();

  Future<void> edit(String id, TtInvoiceEdit edit);

  Future<void> saveNote(String id, String note, {required bool internal});

  Future<void> markSent(String id);

  Future<void> unsend(String id);

  Future<void> markViewed(String id);

  Future<void> cancel(String id);

  Future<void> restore(String id);

  Future<void> delete(String id);

  Future<void> pay(String id, TtPaymentInput payment);

  Future<void> savePaymentDocument(String id, String document);

  Future<void> setRegistryStatus(String id, String label);

  Future<void> saveCommission(String id, double? amount);

  Future<TtInvoice> saveAmount(String id, double amount);

  Future<TtInvoicePdf?> currentPdf(String id);

  Future<TtReportFile> downloadPdf(String id, String fileName);

  Future<void> replacePdf(String id, TtLocalPdf file);

  Future<List<TtUnbilledTime>> unbilledTime(
    String projectId,
    String from,
    String to,
  );

  Future<List<TtUnbilledExpense>> unbilledExpenses(
    String projectId,
    String from,
    String to,
  );

  Future<List<TtBlockingExpense>> blockingExpenses(String projectId);

  Future<Map<String, String>> expenseDates(String projectId);

  Future<Set<String>> confirmedEntryIds(String snapshotId);

  Future<void> ensureRates(Set<String> dates, String currency);

  Future<void> setSkipsConfirmation(TtInvoiceProject project, bool value);

  Future<List<TtCurrencyStats>> registryStatistics();
}
