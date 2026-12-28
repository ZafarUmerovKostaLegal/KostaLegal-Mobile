import 'dart:convert';

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/entities/daily_attendance_report.dart';
import '../domain/entities/workday_settings.dart';
import 'attendance_parsers.dart';

abstract class AttendanceRemoteDataSource {
  Future<AttendanceReport> fetchDailyReport(String day);

  Future<AttendanceReport> fetchPeriodReport({
    required String dateFrom,
    required String dateTo,
  });

  Future<List<AttendanceRecord>> fetchRangeRecords({
    required String dateFrom,
    String? dateTo,
    String? personId,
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

class AttendanceRemoteDataSourceImpl implements AttendanceRemoteDataSource {
  AttendanceRemoteDataSourceImpl({required ApiClient apiClient})
    : _api = apiClient;

  final ApiClient _api;

  void _ensureOk(int status, String body) {
    if (status == 403) {
      throw const AuthException(
        'Нет доступа к данным посещаемости. Обратитесь к администратору.',
      );
    }
    if (status >= 400) {
      throw ServerException(
        body.isNotEmpty ? body : 'Ошибка сервиса посещаемости ($status)',
      );
    }
  }

  @override
  Future<AttendanceReport> fetchDailyReport(String day) async {
    final res = await _api.get(
      '/api/v1/attendance/report/daily',
      queryParameters: {'day': day},
      timeout: const Duration(seconds: 30),
    );
    _ensureOk(res.statusCode, res.body);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return parseDailyAttendanceReport(json);
  }

  @override
  Future<AttendanceReport> fetchPeriodReport({
    required String dateFrom,
    required String dateTo,
  }) async {
    final res = await _api.get(
      '/api/v1/attendance/report/period',
      queryParameters: {'date_from': dateFrom, 'date_to': dateTo},
      timeout: const Duration(minutes: 3),
    );
    _ensureOk(res.statusCode, res.body);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return parsePeriodAttendanceReport(json);
  }

  @override
  Future<List<AttendanceRecord>> fetchRangeRecords({
    required String dateFrom,
    String? dateTo,
    String? personId,
  }) async {
    final query = <String, String>{
      'date_from': dateFrom,
      'max_records_per_device': '5000',
    };
    if (dateTo != null && dateTo.isNotEmpty) query['date_to'] = dateTo;
    if (personId != null) query['person_id'] = personId;

    final res = await _api.get(
      '/api/v1/attendance/hikvision/attendance',
      queryParameters: query,
      timeout: const Duration(seconds: 30),
    );
    _ensureOk(res.statusCode, res.body);
    final raw = jsonDecode(res.body);
    return parseAttendanceRecords(raw);
  }

  @override
  Future<WorkdaySettings> fetchWorkdaySettings() async {
    final res = await _api.get('/api/v1/attendance/settings/workday');
    _ensureOk(res.statusCode, res.body);
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return parseWorkdaySettings(json);
  }

  @override
  Future<WorkdaySettings> saveWorkdaySettings(WorkdaySettings settings) async {
    final res = await _api.patch(
      '/api/v1/attendance/settings/workday',
      body: workdaySettingsToJson(settings),
    );
    _ensureOk(res.statusCode, res.body);
    if (res.body.trim().isEmpty) {
      return fetchWorkdaySettings();
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return parseWorkdaySettings(json);
  }

  @override
  Future<void> uploadExplanation({
    required String day,
    required String cameraEmployeeNo,
    required String status,
    int? appUserId,
    required String filePath,
    required String fileName,
  }) async {
    final fields = <String, String>{
      'day': day,
      'camera_employee_no': cameraEmployeeNo,
      'status': status,
    };
    if (appUserId != null) {
      fields['app_user_id'] = '$appUserId';
    }

    await _api.multipart(
      'POST',
      '/api/v1/attendance/explanations/upload',
      fields: fields,
      fileField: 'file',
      filePath: filePath,
      fileName: fileName,
    );
  }
}
