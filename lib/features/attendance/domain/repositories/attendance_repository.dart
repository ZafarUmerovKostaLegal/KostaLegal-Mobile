import '../entities/daily_attendance_report.dart';
import '../entities/workday_settings.dart';

abstract class AttendanceRepository {
  Future<AttendanceReport> fetchDailyReport(String day);

  Future<AttendanceReport> fetchPeriodReport({
    required String dateFrom,
    required String dateTo,
  });

  Future<List<AttendanceRecord>> fetchRangeRecords({
    required String dateFrom,
    String? dateTo,
  });

  Future<WorkdaySettings> fetchWorkdaySettings();

  Future<WorkdaySettings> saveWorkdaySettings(WorkdaySettings settings);

  Future<void> uploadExplanation({
    required String day,
    required String cameraEmployeeNo,
    required String status,
    int? appUserId,
    required String filePath,
    required String fileName,
  });
}
