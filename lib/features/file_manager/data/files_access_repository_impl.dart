import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/file_admin_models.dart';
import '../domain/files_admin_repository.dart';
import 'disk_repository_impl.dart';
import 'file_admin_parsers.dart';
import 'matters_repository_impl.dart';

class FilesAccessRepositoryImpl implements FilesAccessRepository {
  FilesAccessRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;
  Map<int, StaffPerson>? _staff;

  Future<Object?> _get(String path, [Map<String, String>? query]) async =>
      fileJson(
        await _api.get(
          '$mattersBase$path',
          queryParameters: query,
          timeout: fileSlow,
        ),
      );

  Future<void> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) => _api.send(method, '$mattersBase$path', body: body, timeout: fileSlow);

  String _scope(AccessScope scope) => switch (scope.target) {
    AccessTarget.matter => '/matters/${fileSegment(scope.id)}/security',
    AccessTarget.folder => '/folders/${fileSegment(scope.id)}/access',
    AccessTarget.document => '/documents/${fileSegment(scope.id)}/access',
  };

  T _need<T>(T? value) =>
      value ??
      (throw const ServerException('Сервер вернул неполные данные о доступе'));

  @override
  Future<List<StaffPerson>> staff() async {
    final people = parseStaff(
      fileJson(await _api.get('/api/v1/users/colleagues')),
    );
    _staff = {for (final person in people) person.id: person};
    return people;
  }

  Future<StaffPerson? Function(int id)> _lookup() async {
    if (_staff == null) {
      try {
        await staff();
      } on ServerException {
        return (_) => null;
      }
    }
    return (id) => _staff?[id];
  }

  @override
  Future<Map<String, MatterRisk>> overview() async =>
      parseOverview(await _get('/security/overview'));

  @override
  Future<MatterSecurity> security(String matterId) async => _need(
    parseSecurity(
      await _get(_scope((target: AccessTarget.matter, id: matterId))),
      await _lookup(),
    ),
  );

  @override
  Future<FolderAccess> folder(String id) async => _need(
    parseFolderAccess(
      await _get(_scope((target: AccessTarget.folder, id: id))),
      await _lookup(),
    ),
  );

  @override
  Future<DocumentAccess> document(String id) async => _need(
    parseDocumentAccess(
      await _get(_scope((target: AccessTarget.document, id: id))),
      await _lookup(),
    ),
  );

  @override
  Future<void> putRule(AccessScope scope, RuleInput rule) =>
      _send('PUT', _scope(scope), {
        'userId': rule.userId,
        'userName': rule.userName,
        'level': rule.level,
        'note': rule.terms.note,
        'until': rule.terms.until?.toUtc().toIso8601String(),
        'suspendedUntil': rule.terms.suspendedUntil?.toUtc().toIso8601String(),
      });

  @override
  Future<void> dropRule(AccessScope scope, int userId) =>
      _send('DELETE', '${_scope(scope)}/$userId');

  @override
  Future<void> inherit(String folderId, {required bool on}) => _send(
    'PUT',
    '/folders/${fileSegment(folderId)}/inherit',
    {'inherit': on},
  );

  @override
  Future<void> restrict(String documentId, {required bool on}) => _send(
    'PUT',
    '/documents/${fileSegment(documentId)}/restricted',
    {'restricted': on},
  );

  @override
  Future<ClientMatrix> clientMatrix(String clientId) async => parseClientMatrix(
    await _get('/matrix', {'clientId': clientId}),
    await _lookup(),
  );

  @override
  Future<MatterMatrix> matterMatrix(String matterId) async => parseMatterMatrix(
    await _get('/matters/${fileSegment(matterId)}/access-matrix'),
    await _lookup(),
  );
}
