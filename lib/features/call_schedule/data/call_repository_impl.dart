import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/call_logic.dart';
import '../domain/call_models.dart';
import '../domain/call_repository.dart';
import 'call_parsers.dart';

const _base = '/api/v1/call-schedule';

class CallRepositoryImpl implements CallRepository {
  CallRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<Object?> _json(Future<http.Response> request) async =>
      jsonDecode(utf8.decode((await request).bodyBytes));

  String _files(DateTime day) => '$_base/days/${callYmd(day)}/files';

  @override
  Future<CallMailbox> mailbox() async =>
      parseMailbox(await _json(_api.get('$_base/calendars')));

  @override
  Future<List<CallEvent>> events({
    required DateTime from,
    required DateTime to,
    required String calendarId,
  }) async => parseCallEvents(
    await _json(
      _api.get(
        '$_base/events',
        queryParameters: {
          'start': from.toUtc().toIso8601String(),
          'end': to.toUtc().toIso8601String(),
          'calendarId': calendarId,
        },
      ),
    ),
  );

  @override
  Future<void> create(CallDraft draft, {required String calendarId}) {
    final note = draft.note.trim();
    return _api.post(
      '$_base/events',
      body: {
        'subject': draft.subject.trim(),
        'start': draft.start.toUtc().toIso8601String(),
        'end': draft.end.toUtc().toIso8601String(),
        'body': note.isEmpty ? null : note,
        'meetingUrl': null,
        'calendarId': calendarId == defaultCalendarId ? null : calendarId,
        'timeZone': 'UTC',
      },
    );
  }

  @override
  Future<Map<String, int>> fileCounts(DateTime from, DateTime to) async =>
      parseFileCounts(
        await _json(
          _api.get(
            '$_base/days/files-counts',
            queryParameters: {'from': callYmd(from), 'to': callYmd(to)},
          ),
        ),
      );

  @override
  Future<List<CallDayFile>> files(DateTime day) async =>
      parseDayFiles(await _json(_api.get(_files(day))));

  @override
  Future<CallDayFile> uploadFile(DateTime day, CallLocalFile file) async =>
      parseDayFile(
        await _json(
          _api.multipart(
            'POST',
            _files(day),
            fields: const {},
            fileField: 'file',
            filePath: file.path,
            fileName: file.name,
            timeout: const Duration(minutes: 2),
          ),
        ),
      ) ??
      (throw const ServerException('Сервер не вернул файл'));

  @override
  Future<CallDocument> downloadFile(DateTime day, CallDayFile file) async {
    final response = await _api.getBinary(
      '${_files(day)}/${Uri.encodeComponent(file.id)}/file',
    );
    return (name: file.name, bytes: response.bodyBytes);
  }

  @override
  Future<void> deleteFile(DateTime day, String id) =>
      _api.delete('${_files(day)}/${Uri.encodeComponent(id)}');
}
