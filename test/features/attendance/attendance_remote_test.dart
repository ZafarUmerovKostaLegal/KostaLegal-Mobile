import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/features/attendance/data/attendance_remote_data_source.dart';
import 'package:kosta_legal/features/attendance/data/attendance_repository_impl.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_status.dart';
import 'package:kosta_legal/features/attendance/domain/entities/workday_settings.dart';

class _Api implements ApiClient {
  final gets = <(String, Map<String, String>?, Duration?)>[];
  final patches = <(String, Map<String, dynamic>?)>[];
  final uploads =
      <(String, String, Map<String, String>, String?, String?, String?)>[];
  Object? uploadError;

  @override
  Future<http.Response> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
    Duration? timeout,
  }) async {
    gets.add((path, queryParameters, timeout));
    final Object body = switch (path) {
      '/api/v1/attendance/report/daily' => {
        'date': '2026-01-02',
        'summary': {'total_tracked_users': 2, 'late': 1},
        'items': [
          {'camera_employee_no': '9', 'camera_name': 'Alice', 'status': 'late'},
        ],
      },
      '/api/v1/attendance/report/period' => {
        'date_from': '2026-01-01',
        'date_to': '2026-01-02',
        'workday': {'workday_start': '09:00:00'},
        'items': [
          {
            'date': '2026-01-01',
            'app_user_id': 7,
            'display_name': 'Alice A',
            'position': 'Lawyer',
            'camera_employee_no': '9',
            'status': 'present_on_time',
            'first_event_time': '2026-01-01T09:00:00',
            'last_event_time': '2026-01-01T18:00:00',
          },
        ],
      },
      '/api/v1/attendance/settings/workday' => {
        'workday_start': '8:30:00',
        'workday_end': '17:00:00',
        'daily_hours_norm': 7.5,
      },
      _ => [
        {
          'camera_ip': '192.0.2.1',
          'records': [
            {
              'person_id': '9',
              'time': '2026-01-02T09:00:00',
              'checkpoint': 'Front',
            },
          ],
        },
      ],
    };
    return http.Response(jsonEncode(body), 200);
  }

  @override
  Future<http.Response> patch(String path, {Map<String, dynamic>? body}) async {
    patches.add((path, body));
    return http.Response('', 204);
  }

  @override
  Future<http.Response> multipart(
    String method,
    String path, {
    required Map<String, String> fields,
    String? fileField,
    String? filePath,
    String? fileName,
    List<ApiFile> files = const [],
    List<ApiContent> contents = const [],
    Duration timeout = const Duration(seconds: 60),
  }) async {
    uploads.add((method, path, fields, fileField, filePath, fileName));
    if (uploadError case final error?) throw error;
    return http.Response('', 204);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'daily, period and range endpoints preserve queries and mapping',
    () async {
      final api = _Api();
      final repo = AttendanceRepositoryImpl(
        remote: AttendanceRemoteDataSourceImpl(apiClient: api),
      );
      final daily = await repo.fetchDailyReport('2026-01-02');
      expect(daily.rows.single.status, AttendanceStatus.late);
      expect(daily.rows.single.isMapped, isFalse);
      expect(daily.rows.single.name, 'Alice');
      expect(daily.rows.single.key, '2026-01-02|9');

      final period = await repo.fetchPeriodReport(
        dateFrom: '2026-01-01',
        dateTo: '2026-01-02',
      );
      final alice = period.rows.single;
      expect(period.workdayStart, '09:00:00');
      expect(
        (alice.date, alice.name, alice.department),
        ('2026-01-01', 'Alice A', 'Lawyer'),
      );
      expect(alice.lastTime, DateTime(2026, 1, 1, 18));

      final records = await repo.fetchRangeRecords(
        dateFrom: '2026-01-01',
        dateTo: '2026-01-02',
      );
      expect(records.single.checkpoint, 'Front');
      expect(api.gets.map((g) => g.$1), [
        '/api/v1/attendance/report/daily',
        '/api/v1/attendance/report/period',
        '/api/v1/attendance/hikvision/attendance',
      ]);
      expect(api.gets[0].$2, {'day': '2026-01-02'});
      expect(api.gets[1].$2, {
        'date_from': '2026-01-01',
        'date_to': '2026-01-02',
      });
      expect(api.gets[1].$3, const Duration(minutes: 3));
      expect(api.gets[2].$2, {
        'date_from': '2026-01-01',
        'date_to': '2026-01-02',
        'max_records_per_device': '5000',
      });
    },
  );
  test(
    'workday save falls back to GET; explanation forwards multipart failures',
    () async {
      final api = _Api()..uploadError = StateError('upload rejected');
      final repo = AttendanceRepositoryImpl(
        remote: AttendanceRemoteDataSourceImpl(apiClient: api),
      );
      final saved = await repo.saveWorkdaySettings(
        const WorkdaySettings(
          startTime: '8:30',
          endTime: '17:00',
          dailyHours: 7.5,
        ),
      );
      expect(saved.startTime, '08:30');
      expect(api.patches.single.$1, '/api/v1/attendance/settings/workday');
      expect(api.patches.single.$2, {
        'workday_start': '08:30:00',
        'workday_end': '17:00:00',
        'late_threshold_minutes': 15,
        'daily_hours_norm': 7.5,
      });
      expect(api.gets.single.$1, '/api/v1/attendance/settings/workday');
      await expectLater(
        repo.uploadExplanation(
          day: '2026-01-02',
          cameraEmployeeNo: '9',
          status: 'late',
          appUserId: 7,
          filePath: 'picked.png',
          fileName: 'scan.png',
        ),
        throwsStateError,
      );
      final (method, path, fields, fileField, filePath, fileName) =
          api.uploads.single;
      expect(
        (method, path, fileField, filePath, fileName),
        (
          'POST',
          '/api/v1/attendance/explanations/upload',
          'file',
          'picked.png',
          'scan.png',
        ),
      );
      expect(fields, {
        'day': '2026-01-02',
        'camera_employee_no': '9',
        'status': 'late',
        'app_user_id': '7',
      });
    },
  );
}
