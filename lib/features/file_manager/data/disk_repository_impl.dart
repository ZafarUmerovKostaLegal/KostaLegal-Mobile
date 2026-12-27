import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/file_models.dart';
import '../domain/file_repository.dart';
import 'file_parsers.dart';

const diskBase = '/api/v1/legal-hub/drive';
const fileSlow = Duration(minutes: 3);

Object? fileJson(http.Response response) =>
    jsonDecode(utf8.decode(response.bodyBytes));

String fileSegment(Object value) => Uri.encodeComponent('$value');

Uri fileLink(ApiClient api, Object? raw) {
  final url = raw is String ? raw : '';
  if (url.isEmpty) {
    throw const ServerException('Сервер не вернул ссылку на файл');
  }
  return api.resolve(url);
}

class DiskRepositoryImpl implements DiskRepository {
  DiskRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<Object?> _get(String path, [Map<String, String>? query]) async =>
      fileJson(await _api.get('$diskBase$path', queryParameters: query));

  Future<Object?> _send(
    String method,
    String path,
    Map<String, dynamic>? body,
  ) async => fileJson(
    await _api.send(method, '$diskBase$path', body: body, timeout: fileSlow),
  );

  Map<String, dynamic> _pack(List<DiskItem> items) => {
    'folderIds': [
      for (final item in items)
        if (item.folder) item.id,
    ],
    'fileIds': [
      for (final item in items)
        if (!item.folder) item.id,
    ],
  };

  String _security(String? folderId, [String path = '']) =>
      '/security$path${folderId == null ? '' : '?folderId=${fileSegment(folderId)}'}';

  @override
  Future<DiskView> browse(String? folderId, {bool hidden = false}) async =>
      parseDisk(
        await _get('', {'parentId': ?folderId, 'showHidden': '$hidden'}),
      );

  @override
  Future<DiskSearch> search(
    String query, {
    String? folderId,
    bool hidden = false,
  }) async => parseDiskSearch(
    await _get('/search', {
      'q': query,
      'folderId': ?folderId,
      'showHidden': '$hidden',
    }),
  );

  @override
  Future<List<FolderNode>> tree({bool hidden = false}) async => parseFolders(
    fileMap(await _get('/tree', {'showHidden': '$hidden'}))['folders'],
  );

  @override
  Future<void> createFolder(String name, String? parentId) =>
      _send('POST', '/folders', {'name': name, 'parentId': parentId});

  @override
  Future<void> rename(DiskItem item, String name) => _send(
    'PATCH',
    '/${item.folder ? 'folders' : 'files'}/${fileSegment(item.id)}',
    {'name': name},
  );

  @override
  Future<void> hide(List<DiskItem> items, {required bool hidden}) =>
      _send('POST', '/hide', {..._pack(items), 'hidden': hidden});

  @override
  Future<void> transfer(
    List<DiskItem> items,
    String? targetId, {
    required bool copy,
  }) => _send('POST', copy ? '/copy' : '/move', {
    ..._pack(items),
    'targetId': targetId,
  });

  @override
  Future<void> remove(List<DiskItem> items) =>
      _send('POST', '/delete', _pack(items));

  @override
  Future<ZipLink> zip(List<DiskItem> items, String name) async {
    final data = fileMap(
      await _send('POST', '/zip/link', {..._pack(items), 'name': name}),
    );
    final files = data['files'];
    final size = data['sizeBytes'];
    return (
      uri: fileLink(_api, data['url']),
      name: '${data['fileName'] ?? '$name.zip'}',
      files: files is num ? files.toInt() : 0,
      size: size is num ? size.toInt() : 0,
    );
  }

  @override
  Future<List<DiskGrant>> grants(String? folderId) async =>
      parseGrants(await _get(_security(folderId)));

  @override
  Future<void> grant(String? folderId, DiskGrant grant) =>
      _send('PUT', _security(folderId), {
        'userId': grant.userId,
        'userName': grant.userName,
        'level': grant.level.name,
        'note': grant.note,
      });

  @override
  Future<void> revoke(String? folderId, int userId) =>
      _send('DELETE', _security(folderId, '/$userId'), null);

  @override
  Future<List<DeletedFile>> deleted() async =>
      parseDeleted(await _get('/deleted'));

  @override
  Future<void> restore(String id) =>
      _send('POST', '/deleted/${fileSegment(id)}/restore', null);

  @override
  Future<List<FilePerson>> colleagues() async =>
      parsePeople(fileJson(await _api.get('/api/v1/users/colleagues')));
}
