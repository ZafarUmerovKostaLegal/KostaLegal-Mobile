import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/security_logic.dart';
import '../domain/security_models.dart';
import '../domain/security_repository.dart';
import 'security_parsers.dart';

const _base = '/api/v1/file-guard';
const _batch = 200;
const _patience = Duration(seconds: 40);

class SecurityRepositoryImpl implements SecurityRepository {
  SecurityRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<http.Response> _call(Future<http.Response> request) async {
    try {
      return await request;
    } on ServerException catch (e) {
      throw e.message.contains('File guard service unavailable')
          ? const ServerException('Служба защиты файлов временно недоступна')
          : e;
    }
  }

  Future<Object?> _json(String path, [Map<String, String>? query]) async {
    final response = await _call(
      _api.get('$_base/$path', queryParameters: query, timeout: _patience),
    );
    final body = utf8.decode(response.bodyBytes);
    return body.trim().isEmpty ? null : jsonDecode(body);
  }

  @override
  Future<List<GuardEvent>> events() async =>
      parseGuardEvents(await _json('events', {'limit': '$eventFeedLimit'}));

  @override
  Future<SecurityFile> file(String eventId, String name) async {
    final response = await _call(
      _api.getBinary('$_base/events/${Uri.encodeComponent(eventId)}/file'),
    );
    return (name: safeName(name), bytes: response.bodyBytes);
  }

  @override
  Future<List<GuardLimit>> limits() async =>
      parseGuardLimits(await _json('policies'));

  @override
  Future<void> saveLimit(GuardLimit limit) => _call(
    _api.put(
      '$_base/policies',
      body: {
        'host': limit.host,
        'windowsUser': limit.account,
        'dailyLimitMb': limit.megabytes,
      },
    ),
  );

  @override
  Future<GuardStorage> storage() async =>
      parseGuardStorage(await _json('storage'));

  @override
  Future<void> deleteFiles(List<String> ids) async {
    final unique = ids.where(isStoredId).toSet().toList();
    if (unique.isEmpty) throw const ServerException('Не выбраны файлы');
    for (var start = 0; start < unique.length; start += _batch) {
      await _call(
        _api.post(
          '$_base/storage/remove',
          body: {
            'ids': unique.sublist(
              start,
              math.min(start + _batch, unique.length),
            ),
          },
        ),
      );
    }
  }
}
