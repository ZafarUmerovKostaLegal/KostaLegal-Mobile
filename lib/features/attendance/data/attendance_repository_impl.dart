import '../domain/entities/daily_attendance_report.dart';
import '../domain/entities/workday_settings.dart';
import '../domain/repositories/attendance_repository.dart';
import 'attendance_remote_data_source.dart';

class AttendanceRepositoryImpl implements AttendanceRepository {
  AttendanceRepositoryImpl({required AttendanceRemoteDataSource remote})
    : _remote = remote;

  final AttendanceRemoteDataSource _remote;

  @override
  Future<AttendanceReport> fetchDailyReport(String day) =>
      _remote.fetchDailyReport(day);

  @override
  Future<AttendanceReport> fetchPeriodReport({
    required String dateFrom,
    required String dateTo,
  }) => _remote.fetchPeriodReport(dateFrom: dateFrom, dateTo: dateTo);

  @override
  Future<List<AttendanceRecord>> fetchRangeRecords({
    required String dateFrom,
    String? dateTo,
  }) => _remote.fetchRangeRecords(dateFrom: dateFrom, dateTo: dateTo);

  @override
  Future<WorkdaySettings> fetchWorkdaySettings() =>
      _remote.fetchWorkdaySettings();

  @override
  Future<WorkdaySettings> saveWorkdaySettings(WorkdaySettings settings) =>
      _remote.saveWorkdaySettings(settings);

  @override
  Future<void> uploadExplanation({
    required String day,
    required String cameraEmployeeNo,
    required String status,
    int? appUserId,
    required String filePath,
    required String fileName,
  }) => _remote.uploadExplanation(
    day: day,
    cameraEmployeeNo: cameraEmployeeNo,
    status: status,
    appUserId: appUserId,
    filePath: filePath,
    fileName: fileName,
  );
}
