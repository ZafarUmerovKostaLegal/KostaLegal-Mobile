import '../entities/tt_report_filters.dart';

abstract interface class TtReportPrefs {
  TtReportFilters? read(DateTime today);

  Future<void> write(TtReportFilters filters);
}
