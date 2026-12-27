import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/corr_letter.dart';
import '../domain/corr_models.dart';
import '../domain/corr_repository.dart';
import 'corr_letter_docx.dart';
import 'corr_parsers.dart';

const _base = '/api/v1/correspondence';
const _slow = Duration(minutes: 2);

Future<Uint8List?> _bundledLogo() async {
  try {
    final data = await rootBundle.load('assets/icons/letterhead.png');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}

class CorrRepositoryImpl implements CorrRepository {
  CorrRepositoryImpl({
    required ApiClient apiClient,
    Future<Uint8List?> Function() logo = _bundledLogo,
  }) : _api = apiClient,
       _logo = logo;

  final ApiClient _api;
  final Future<Uint8List?> Function() _logo;

  Future<Object?> _json(Future<http.Response> request) async =>
      jsonDecode(utf8.decode((await request).bodyBytes));

  Future<CorrDocument> _document(Future<http.Response> request) async =>
      parseCorrDocument(await _json(request)) ??
      (throw const ServerException('Сервер вернул неполный документ'));

  String _path(String id) => '$_base/${Uri.encodeComponent(id)}';

  String _file(String id, CorrFile file) =>
      '${_path(id)}/attachments/${Uri.encodeComponent(file.id)}';

  Future<CorrDocument> _create(String path, CorrDraft draft) {
    final note = draft.note.trim();
    return _document(
      _api.multipart(
        'POST',
        '$_base/$path',
        fields: {
          'counterparty': draft.counterparty.trim(),
          'subject': draft.subject.trim(),
          'docType': draft.type.name,
          if (note.isNotEmpty) 'comment': note,
          if (draft.partner case final partner?)
            'partnerUserId': '${partner.id}',
        },
        files: [
          for (final file in draft.files)
            (field: 'files', path: file.path, name: file.name),
        ],
        timeout: _slow,
      ),
    );
  }

  @override
  Future<CorrPage> list(Map<String, String> query) async =>
      parseCorrPage(await _json(_api.get('$_base/', queryParameters: query)));

  @override
  Future<CorrStats> stats() async =>
      parseCorrStats(await _json(_api.get('$_base/stats')));

  @override
  Future<CorrDocument> document(String id) => _document(_api.get(_path(id)));

  @override
  Future<List<CorrPerson>> partners() async =>
      parseCorrPeople(await _json(_api.get('/api/v1/users/partners')));

  @override
  Future<List<CorrPerson>> colleagues() async =>
      parseCorrPeople(await _json(_api.get('/api/v1/users/colleagues')));

  @override
  Future<CorrDocument> registerIncoming(CorrDraft draft) =>
      _create('incoming', draft);

  @override
  Future<CorrDocument> registerOutgoing(CorrDraft draft) =>
      _create('outgoing', draft);

  @override
  Future<CorrDocument> createDraft(CorrDraft draft) =>
      _create('outgoing/draft', draft);

  @override
  Future<CorrDocument> updateDraft(String id, CorrDraft draft) => _document(
    _api.patch(
      _path(id),
      body: {
        'counterparty': draft.counterparty.trim(),
        'subject': draft.subject.trim(),
      },
    ),
  );

  @override
  Future<CorrContent> letterFile(CorrLetter letter) => _letter(letter, '');

  Future<CorrContent> _letter(CorrLetter letter, String qrUrl) async {
    final logo = await _logo();
    return (
      name: corrLetterFileName(letter),
      bytes: buildLetterDocx(letter, logo: logo, qrUrl: qrUrl),
    );
  }

  Future<String> _downloadUrl(String id) async {
    try {
      final data = await _json(
        _api.post('${_path(id)}/download-qr', body: const <String, Object?>{}),
      );
      final url = data is Map ? '${data['url'] ?? ''}'.trim() : '';
      return url.startsWith('/') ? '${ApiConfig.gatewayBase}$url' : url;
    } catch (_) {
      return '';
    }
  }

  @override
  Future<CorrDocument> attachLetter(String id, CorrLetter letter) async {
    final content = await _letter(letter, await _downloadUrl(id));
    final folder = await Directory.systemTemp.createTemp('letter');
    try {
      final file = File('${folder.path}/letter.docx');
      await file.writeAsBytes(content.bytes);
      return await upload(id, (
        path: file.path,
        name: content.name,
        size: content.bytes.length,
      ), CorrFileKind.attachment);
    } finally {
      await folder.delete(recursive: true).then((_) {}, onError: (_) {});
    }
  }

  @override
  Future<CorrDocument> submitReview(String id, int partnerId) => _document(
    _api.post('${_path(id)}/submit-review', body: {'partnerUserId': partnerId}),
  );

  @override
  Future<CorrDocument> approve(String id) =>
      _document(_api.post('${_path(id)}/approve'));

  @override
  Future<CorrDocument> reject(String id, String reason) =>
      _document(_api.post('${_path(id)}/reject', body: {'comment': reason}));

  @override
  Future<CorrDocument> acknowledge(String id) =>
      _document(_api.post('${_path(id)}/acknowledge'));

  @override
  Future<void> archive(String id) => _api.post('${_path(id)}/archive');

  @override
  Future<void> delete(String id) => _api.delete(_path(id));

  @override
  Future<List<CorrComment>> comments(String id) async =>
      parseCorrComments(await _json(_api.get('${_path(id)}/comments')));

  @override
  Future<CorrComment> addComment(String id, String text) async =>
      parseCorrComment(
        await _json(_api.post('${_path(id)}/comments', body: {'body': text})),
      ) ??
      (throw const ServerException('Сервер не вернул комментарий'));

  @override
  Future<CorrDocument> upload(
    String id,
    CorrLocalFile file,
    CorrFileKind kind,
  ) => _document(
    _api.multipart(
      'POST',
      '${_path(id)}/attachments',
      fields: {'attachmentKind': kind.name},
      files: [(field: 'file', path: file.path, name: file.name)],
      timeout: _slow,
    ),
  );

  Future<CorrContent> _content(String id, CorrFile file, String view) async {
    final response = await _api.getBinary(
      '${_file(id, file)}/$view',
      timeout: _slow,
    );
    return (name: file.name, bytes: response.bodyBytes);
  }

  @override
  Future<CorrContent> download(String id, CorrFile file) =>
      _content(id, file, 'file');

  @override
  Future<CorrContent> preview(String id, CorrFile file) =>
      _content(id, file, 'preview');
}
