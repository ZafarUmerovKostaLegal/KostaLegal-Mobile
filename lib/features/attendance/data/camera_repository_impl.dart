import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/entities/camera_data.dart';
import '../domain/repositories/camera_repository.dart';
import 'attendance_parsers.dart';

const _ingest = '/api/v1/attendance/hikvision/ingest';

class CameraRepositoryImpl implements CameraRepository {
  CameraRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Object? _decode(http.Response response) {
    final body = utf8.decode(response.bodyBytes);
    return body.trim().isEmpty ? null : jsonDecode(body);
  }

  Future<T> _explained<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on ServerException catch (error) {
      final reason = upstreamReason(error.message);
      throw ServerException(switch (reason) {
        'Backfill already running' =>
          'Загрузка с камер уже идёт — дождитесь окончания',
        'Only administrators, partners and IT can load camera data' =>
          'Загружать данные камер могут администраторы, партнёры и IT',
        'Attendance service unavailable' ||
        'Attendance service not configured' => 'Сервис посещаемости недоступен',
        _ => reason,
      });
    }
  }

  @override
  Future<CameraStatus> status() => _explained(
    () async => parseCameraStatus(
      _decode(
        await _api.get('$_ingest/status', timeout: const Duration(seconds: 30)),
      ),
    ),
  );

  @override
  Future<void> reload({required String dateFrom, required String dateTo}) =>
      _explained(
        () => _api.send(
          'POST',
          '$_ingest/backfill?date_from=$dateFrom&date_to=$dateTo',
        ),
      );

  @override
  Future<CameraImport> importCsv({
    required String path,
    required String name,
  }) => _explained(
    () async => parseCameraImport(
      _decode(
        await _api.multipart(
          'POST',
          '$_ingest/import-csv',
          fields: const {},
          files: [(field: 'file', path: path, name: name)],
          timeout: const Duration(minutes: 5),
        ),
      ),
    ),
  );
}
