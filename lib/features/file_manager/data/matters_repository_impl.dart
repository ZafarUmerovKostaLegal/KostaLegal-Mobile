import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/file_models.dart';
import '../domain/file_repository.dart';
import 'disk_repository_impl.dart';
import 'file_parsers.dart';

const mattersBase = '/api/v1/files';

class MattersRepositoryImpl implements MattersRepository {
  MattersRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<Object?> _get(String path, [Map<String, String>? query]) async =>
      fileJson(await _api.get('$mattersBase$path', queryParameters: query));

  Future<void> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) => _api.send(method, '$mattersBase$path', body: body, timeout: fileSlow);

  String _doc(String id, [String path = '']) =>
      '/documents/${fileSegment(id)}$path';

  Map<String, dynamic> _place(String key, String? id) =>
      id == null ? {'moveToRoot': true} : {key: id};

  @override
  Future<FilesDirectory> directory() async =>
      parseDirectory(await _get('/clients'));

  @override
  Future<MatterView> browse(String matterId, String? folderId) async =>
      parseMatter(
        await _get('/matters/${fileSegment(matterId)}/browse', {
          'folderId': ?folderId,
        }),
      ) ??
      (throw const ServerException('Сервер вернул неполные данные дела'));

  @override
  Future<void> createFolder(String matterId, String name, String? parentId) =>
      _send('POST', '/matters/${fileSegment(matterId)}/folders', {
        'name': name,
        'parentId': parentId,
      });

  @override
  Future<void> renameFolder(String id, String name) =>
      _send('PATCH', '/folders/${fileSegment(id)}', {'name': name});

  @override
  Future<void> moveFolder(String id, String? parentId) => _send(
    'PATCH',
    '/folders/${fileSegment(id)}',
    _place('parentId', parentId),
  );

  @override
  Future<void> deleteFolder(String id) =>
      _send('DELETE', '/folders/${fileSegment(id)}');

  @override
  Future<DocDetail> document(String id) async =>
      parseDetail(await _get(_doc(id))) ??
      (throw const ServerException('Сервер вернул неполный документ'));

  @override
  Future<void> updateDocument(
    String id, {
    String? name,
    String? docType,
    String? description,
  }) => _send('PATCH', _doc(id), {
    'name': ?name,
    'docType': ?docType,
    'description': ?description,
  });

  @override
  Future<void> moveDocument(String id, String? folderId) =>
      _send('PATCH', _doc(id), _place('folderId', folderId));

  @override
  Future<void> checkout(String id) => _send('POST', _doc(id, '/checkout'));

  @override
  Future<void> discardCheckout(String id) =>
      _send('POST', _doc(id, '/discard-checkout'));

  @override
  Future<void> checkin(String id, {PickedFile? file, String comment = ''}) =>
      _api.multipart(
        'POST',
        '$mattersBase${_doc(id, '/checkin')}',
        fields: {'comment': comment},
        files: [
          if (file != null) (field: 'file', path: file.path, name: file.name),
        ],
        timeout: fileSlow,
      );

  @override
  Future<void> restoreVersion(String id, int version) =>
      _send('POST', _doc(id, '/versions/$version/restore'));

  @override
  Future<void> deleteDocument(String id) => _send('DELETE', _doc(id));

  @override
  Future<List<MatterDoc>> recent() async => parseDocs(await _get('/recent'));

  @override
  Future<DocSearch> search(String query, {FileKind? kind}) async {
    final data = await _get('/search', {'q': query, 'kind': ?kind?.name});
    final documents = parseDocs(data);
    final total = fileMap(data)['total'];
    return (
      documents: documents,
      total: total is num ? total.toInt() : documents.length,
    );
  }

  @override
  Future<FilesFavorites> favorites() async =>
      parseFavorites(await _get('/favorites'));

  @override
  Future<void> favorite(
    FavoriteKind kind,
    String id, {
    required String matterId,
    required bool on,
  }) => on
      ? _send('PUT', '/favorites', {
          'kind': kind.name,
          'targetId': id,
          'matterId': matterId,
        })
      : _send('DELETE', '/favorites/${kind.name}/${fileSegment(id)}');

  String _trash(TrashItem item) =>
      '/trash/${item.folder ? 'folder' : 'document'}/${fileSegment(item.id)}';

  @override
  Future<List<TrashItem>> trash({bool archived = false}) async => parseTrash(
    await _get('/trash', archived ? const {'archived': 'true'} : null),
  );

  @override
  Future<void> restoreTrash(TrashItem item) =>
      _send('POST', '${_trash(item)}/restore');

  @override
  Future<void> purgeTrash(TrashItem item) => _send('DELETE', _trash(item));

  @override
  Future<List<AccessRequest>> requests({bool all = false}) async =>
      parseRequests(
        await _get('/access-requests', {'status': all ? 'all' : 'pending'}),
      );

  @override
  Future<void> requestAccess(String matterId, FileLevel level, String reason) =>
      _send('POST', '/access-requests', {
        'matterId': matterId,
        'level': level.name,
        'reason': reason,
      });

  @override
  Future<void> decide(String requestId, {FileLevel? level}) => _send(
    'POST',
    '/access-requests/${fileSegment(requestId)}/decision',
    {'approve': level != null, 'level': ?level?.name},
  );
}
