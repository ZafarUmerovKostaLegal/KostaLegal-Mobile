import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/file_logic.dart';
import '../domain/file_models.dart';
import '../domain/file_repository.dart';
import 'disk_repository_impl.dart';
import 'file_parsers.dart';
import 'matters_repository_impl.dart';

const _chunkLimit = 8 * 1024 * 1024;
const _pauses = [1, 2, 4, 8, 15, 30];
const _busy = {408, 425, 429, 500, 502, 503, 504};

const fileTypes = {
  'pdf': 'application/pdf',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'gif': 'image/gif',
  'webp': 'image/webp',
  'bmp': 'image/bmp',
  'heic': 'image/heic',
  'doc': 'application/msword',
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ppt': 'application/vnd.ms-powerpoint',
  'pptx':
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'csv': 'text/csv',
  'txt': 'text/plain',
  'zip': 'application/zip',
  'eml': 'message/rfc822',
  'msg': 'application/vnd.ms-outlook',
  'mp4': 'video/mp4',
  'mov': 'video/quicktime',
  'mp3': 'audio/mpeg',
  'm4a': 'audio/mp4',
  'wav': 'audio/wav',
};

class FileUploadsImpl implements FileUploads {
  FileUploadsImpl({
    required ApiClient apiClient,
    this.wait = Future<void>.delayed,
  }) : _api = apiClient;

  final ApiClient _api;
  final Future<void> Function(Duration pause) wait;

  String _uploads(UploadTarget target) =>
      target.matterId == null ? '$diskBase/uploads' : '$mattersBase/uploads';

  String _session(UploadTarget target, String id, [String part = '']) =>
      '${_uploads(target)}/${fileSegment(id)}$part';

  Future<http.Response> _try(
    UploadSession session,
    Future<http.Response> Function() send,
  ) async {
    for (var attempt = 0; ; attempt++) {
      if (session.canceled) throw const UploadCanceled();
      final last = attempt == _pauses.length;
      try {
        final response = await send();
        if (!_busy.contains(response.statusCode)) return response;
        if (last) throw ServerException(_problem(response));
      } on NetworkException {
        if (last) rethrow;
      }
      await wait(Duration(seconds: _pauses[attempt]));
    }
  }

  String _problem(http.Response response) {
    try {
      final detail = fileMap(fileJson(response))['detail'];
      final text = detail is Map ? detail['message'] : detail;
      if (text is String && text.isNotEmpty) return text;
    } on FormatException {
      return 'Не удалось загрузить файл';
    }
    return 'Не удалось загрузить файл';
  }

  int? _received(Object? raw) {
    final data = fileMap(raw);
    final value = data['received'] ?? fileMap(data['detail'])['received'];
    return value is num ? value.toInt() : null;
  }

  UploadResult _result(Object? raw, String name) {
    final row = fileRows(fileMap(raw)['results']).firstOrNull ?? const {};
    final document = fileMap(row['document'] ?? fileMap(raw)['file'])['name'];
    return (
      outcome:
          UploadOutcome.values.asNameMap()[row['status']] ??
          UploadOutcome.created,
      name: document is String && document.isNotEmpty ? document : name,
    );
  }

  @override
  Future<UploadResult> upload(
    UploadTarget target,
    PickedFile file,
    UploadSession session, {
    bool allowDuplicate = false,
    void Function(int sent)? onProgress,
  }) async {
    var received = 0;
    var chunk = _chunkLimit;
    void read(http.Response response) {
      final data = fileMap(fileJson(response));
      received = _received(data) ?? received;
      if (data['chunkSize'] case final num size when size > 0) {
        chunk = math.min(size.toInt(), _chunkLimit);
      }
      onProgress?.call(received);
    }

    if (session.remoteId case final id?) {
      final response = await _try(
        session,
        () => _api.get(
          _session(target, id),
          allowErrorStatuses: const {404, ..._busy},
        ),
      );
      if (response.statusCode == 404) {
        session.remoteId = null;
      } else {
        read(response);
      }
    }
    if (session.remoteId == null) {
      final response = await _try(
        session,
        () => _start(target, file, allowDuplicate),
      );
      final id = fileMap(fileJson(response))['id'];
      if (id is! String || id.isEmpty) {
        throw const ServerException('Сервер не начал загрузку');
      }
      session.remoteId = id;
      read(response);
    }

    final id = session.remoteId!;
    final source = await File(file.path).open();
    try {
      for (var stalled = 0; received < file.size;) {
        final offset = received;
        await source.setPosition(offset);
        final bytes = await source.read(math.min(chunk, file.size - offset));
        if (bytes.isEmpty) {
          throw const ServerException('Файл изменился во время загрузки');
        }
        final response = await _try(
          session,
          () => _api.putBytes(
            '${_session(target, id)}?offset=$offset',
            bytes,
            allowErrorStatuses: const {409, ..._busy},
          ),
        );
        read(response);
        stalled = received > offset ? 0 : stalled + 1;
        if (stalled > 3) throw ServerException(_problem(response));
      }
    } finally {
      await source.close();
    }
    if (session.canceled) throw const UploadCanceled();
    final done = await _try(
      session,
      () => _api.send(
        'POST',
        _session(target, id, '/complete'),
        timeout: const Duration(minutes: 10),
        allowErrorStatuses: const {408, 425, 429, 502, 503, 504},
      ),
    );
    session.remoteId = null;
    return _result(fileJson(done), file.name);
  }

  Future<http.Response> _start(
    UploadTarget target,
    PickedFile file,
    bool allowDuplicate,
  ) {
    final matter = target.matterId;
    return _api.send(
      'POST',
      matter == null
          ? _uploads(target)
          : '$mattersBase/matters/${fileSegment(matter)}/uploads',
      body: {
        'name': file.name,
        'size': file.size,
        'contentType':
            fileTypes[fileExtension(file.name)] ?? 'application/octet-stream',
        if (matter == null)
          'parentId': target.folderId
        else ...{
          'folderId': target.folderId,
          'documentId': target.documentId,
          'comment': target.comment,
          'allowDuplicate': allowDuplicate,
        },
      },
      allowErrorStatuses: _busy,
    );
  }

  @override
  Future<void> discard(UploadTarget target, UploadSession session) async {
    final id = session.remoteId;
    session
      ..canceled = true
      ..remoteId = null;
    if (id != null) await _api.delete(_session(target, id));
  }
}
