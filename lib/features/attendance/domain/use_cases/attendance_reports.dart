import '../entities/attendance_row.dart';
import '../entities/attendance_status.dart';
import '../repositories/attendance_repository.dart';
import '../utils/attendance_logic.dart';

typedef AttendanceLoadResult = ({
  List<AttendanceRow> rows,
  String? workdayStart,
});

class AttendanceReports {
  const AttendanceReports(this._repository);

  final AttendanceRepository _repository;

  static const dailyFallbackMaxDays = 7;

  Future<AttendanceLoadResult> load({
    required String dateFrom,
    required String dateTo,
    required String today,
  }) async {
    if (dateFrom == dateTo) {
      final report = await _repository.fetchDailyReport(dateFrom);
      var rows = report.rows.where(isEmployeeRow).toList();
      if (rows.isNotEmpty && rows.every((r) => r.firstTime == null)) {
        try {
          final records = await _repository.fetchRangeRecords(
            dateFrom: dateFrom,
            dateTo: dateFrom,
          );
          rows = applyLivePunches(
            rows: rows,
            records: records,
            day: dateFrom,
            workdayStart: report.workdayStart,
            lateThresholdMinutes: report.lateThresholdMinutes ?? 0,
          );
        } catch (_) {}
      }
      return (rows: rows, workdayStart: report.workdayStart);
    }

    final report = await _repository.fetchPeriodReport(
      dateFrom: dateFrom,
      dateTo: dateTo,
    );
    var rows = report.rows.where(isEmployeeRow).toList();
    var workdayStart = report.workdayStart;
    final days = daysInclusive(dateFrom, dateTo);
    if (rows.isNotEmpty &&
        rows.every((r) => r.firstTime == null) &&
        days.length <= dailyFallbackMaxDays) {
      final daily = await Future.wait(days.map(_repository.fetchDailyReport));
      rows = [for (final d in daily) ...d.rows.where(isEmployeeRow)];
      workdayStart ??= daily
          .map((d) => d.workdayStart)
          .whereType<String>()
          .firstOrNull;
    }
    return (rows: relevantPeriodRows(rows, today), workdayStart: workdayStart);
  }

  bool canUploadExplanation(AttendanceRow row) {
    final status = row.status;
    return (status == AttendanceStatus.late ||
            status == AttendanceStatus.absent) &&
        (row.cameraEmployeeNo?.isNotEmpty ?? false);
  }

  Future<void> uploadExplanation({
    required AttendanceRow row,
    required String filePath,
    required String fileName,
  }) async {
    if (!canUploadExplanation(row)) {
      throw ArgumentError.value(row.key, 'row', 'Cannot upload explanation');
    }
    return _repository.uploadExplanation(
      day: row.date,
      cameraEmployeeNo: row.cameraEmployeeNo!,
      status: row.status!.apiValue,
      appUserId: row.appUserId,
      filePath: filePath,
      fileName: fileName,
    );
  }
}
