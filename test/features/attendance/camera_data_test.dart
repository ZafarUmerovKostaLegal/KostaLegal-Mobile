import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/attendance/data/attendance_exporter_impl.dart';
import 'package:kosta_legal/features/attendance/data/attendance_markers_repository_impl.dart';
import 'package:kosta_legal/features/attendance/data/attendance_parsers.dart';
import 'package:kosta_legal/features/attendance/data/attendance_remote_data_source.dart';
import 'package:kosta_legal/features/attendance/data/camera_repository_impl.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_status.dart';

import 'attendance_bloc_test.dart' show row;

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'test-token';

  @override
  Future<void> deleteAccessToken() async {}
}

ApiClient _api(Future<http.Response> Function(http.Request) handler) =>
    ApiClient(
      sessionTokens: _Tokens(),
      gatewayBase: () => 'https://example.test',
      httpClient: MockClient(handler),
    );

http.Response _json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

Map<String, String> _parts(List<int> bytes) => {
  for (final file in ZipDecoder().decodeBytes(bytes))
    file.name: utf8.decode(file.content as List<int>),
};

void main() {
  test('camera status, reload query and explained refusals', () async {
    final requests = <http.Request>[];
    var status = 200;
    Object detail = '';
    final repo = CameraRepositoryImpl(
      apiClient: _api((request) async {
        requests.add(request);
        if (status != 200) return _json({'detail': detail}, status);
        return _json({
          'events_total': 7,
          'min_event_time': '2026-01-01T09:00:00+00:00',
          'max_event_time': null,
          'poller_running': true,
          'last_poll_error': '',
          'backfill_running': false,
          'backfill_result': {
            'upserted': 5,
            'device_errors': ['192.0.2.1: timeout'],
          },
        });
      }),
    );
    final value = await repo.status();
    expect((value.total, value.loaded, value.silentCameras), (7, 5, 1));
    expect(value.from, DateTime.utc(2026, 1, 1, 9));
    expect(value.pollError, isNull);

    await repo.reload(dateFrom: '2026-01-01', dateTo: '2026-01-02');
    expect(requests.last.method, 'POST');
    expect(
      '${requests.last.url}',
      'https://example.test/api/v1/attendance/hikvision/ingest/backfill'
          '?date_from=2026-01-01&date_to=2026-01-02',
    );

    status = 409;
    detail = '{"detail":"Backfill already running"}';
    await expectLater(
      repo.reload(dateFrom: 'a', dateTo: 'b'),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          'Загрузка с камер уже идёт — дождитесь окончания',
        ),
      ),
    );
  });

  test('import result and nested error text', () {
    final result = parseCameraImport({
      'rows_mapped': 3,
      'upserted': 2,
      'date_min': '2026-01-01',
      'date_max': '2026-01-03',
      'unmapped_names': {'Bob': 4},
    });
    expect((result.mapped, result.stored), (3, 2));
    expect(result.unmapped, ['Bob']);
    expect(result.to, DateTime(2026, 1, 3));
    expect(upstreamReason('{"detail":"{\\"detail\\":\\"bad\\"}"}'), 'bad');
    expect(upstreamReason('{"detail":[{"msg":"required"}]}'), 'required');
    expect(upstreamReason('plain'), 'plain');
  });

  test('markers retry while the snapshot is being built', () async {
    var calls = 0;
    final repo = AttendanceMarkersRepositoryImpl(
      snapshotPause: Duration.zero,
      apiClient: _api((request) async {
        expect(request.url.path, endsWith('/report/range'));
        calls++;
        return _json(
          calls == 1
              ? {
                  'items': <Object>[],
                  'snapshot': {'status': 'building'},
                }
              : {
                  'items': [
                    {
                      'date': '2026-01-05',
                      'app_user_id': 7,
                      'status': 'late',
                      'first_event_time': '2026-01-05T09:40:00',
                      'explanation_text': 'Пробки',
                    },
                    {
                      'date': '2026-01-05',
                      'app_user_id': 8,
                      'status': 'absent',
                    },
                    {'date': '2026-01-05', 'app_user_id': 7, 'status': 'x'},
                  ],
                },
        );
      }),
    );
    final markers = await repo.markers(
      dateFrom: '2026-01-01',
      dateTo: '2026-01-31',
      userId: 7,
    );
    expect(calls, 2);
    expect(markers.single.arrival, DateTime(2026, 1, 5, 9, 40));
    expect(markers.single.explanation, 'Пробки');
  });

  test('markers fall back to the period report of one person', () async {
    final urls = <Uri>[];
    final repo = AttendanceMarkersRepositoryImpl(
      apiClient: _api((request) async {
        urls.add(request.url);
        if (request.url.path.endsWith('/range')) {
          return _json({'detail': 'forbidden'}, 403);
        }
        return _json({
          'date_from': '2026-01-01',
          'date_to': '2026-01-31',
          'items': [
            for (final status in ['late', 'absent', 'present_on_time'])
              {'date': '2026-01-05', 'app_user_id': 7, 'status': status},
          ],
        });
      }),
    );
    final markers = await repo.markers(
      dateFrom: '2026-01-01',
      dateTo: '2026-01-31',
      userId: 7,
    );
    expect(markers.map((m) => m.late), [true, false]);
    expect(urls.last.queryParameters['app_user_id'], '7');
  });

  test('period workbook has a summary and a row per day', () async {
    final exporter = AttendanceExporterImpl(
      remote: AttendanceRemoteDataSourceImpl(
        apiClient: _api((_) async => _json([])),
      ),
      clock: () => DateTime(2026, 1, 6, 12),
    );
    final file = await exporter.period(
      dateFrom: '2026-01-05',
      dateTo: '2026-01-06',
      rows: [
        row(
          'Alice',
          date: '2026-01-05',
          status: AttendanceStatus.late,
          first: DateTime(2026, 1, 5, 9, 40),
          last: DateTime(2026, 1, 5, 18),
        ),
        row('Bob', date: '2026-01-05', status: AttendanceStatus.absent),
        row('Alice', date: '2026-01-06', first: DateTime(2026, 1, 6, 9)),
      ],
    );
    expect(file.name, 'Посещаемость_2026-01-05_2026-01-06.xlsx');
    final parts = _parts(file.bytes);
    final summary = parts['xl/worksheets/sheet1.xml']!;
    expect(summary, contains('05.01.2026 — 06.01.2026'));
    expect(summary, contains('11:20'));
    final days = parts['xl/worksheets/sheet2.xml']!;
    expect(days, contains('Опоздал'));
    expect(days, contains('Не пришёл'));
    expect(days, contains('3:00 (в офисе)'));
  });

  test('employee workbook counts real marks and stops at today', () async {
    late Uri asked;
    final exporter = AttendanceExporterImpl(
      remote: AttendanceRemoteDataSourceImpl(
        apiClient: _api((request) async {
          asked = request.url;
          return _json([
            {
              'camera_ip': '192.0.2.1',
              'records': [
                for (final time in ['09:00:00', '12:00:00', '18:00:00'])
                  {
                    'person_id': 'cam-9',
                    'name': 'Alice',
                    'time': '2026-01-05T$time',
                    'label': 'Вход',
                    'attendance_status': 'checkIn',
                  },
              ],
            },
          ]);
        }),
      ),
      clock: () => DateTime(2026, 1, 7),
    );
    final file = await exporter.employee(
      name: 'Alice / A',
      dateFrom: '2026-01-01',
      dateTo: '2026-01-31',
      rows: [
        row(
          'Alice',
          date: '2026-01-05',
          camera: 'cam-9',
          first: DateTime(2026, 1, 5, 9),
          last: DateTime(2026, 1, 5, 18),
        ),
      ],
    );
    expect(file.name, 'Посещаемость_Alice_A_2026-01-01_2026-01-31.xlsx');
    expect(asked.queryParameters['person_id'], 'cam-9');
    expect(asked.queryParameters['date_to'], '2026-01-07');
    final parts = _parts(file.bytes);
    final sheet = parts['xl/worksheets/sheet1.xml']!;
    expect(sheet, contains('Дней: 5    С отметками: 1    Без отметок: 4'));
    expect(sheet, contains('<v>3</v>'));
    expect(sheet, isNot(contains('08.01.2026')));
    expect(parts['xl/worksheets/sheet2.xml'], contains('checkIn'));
  });
}
