import '../../../core/network/api_client.dart';
import '../domain/file_admin_models.dart';
import '../domain/file_models.dart';
import '../domain/files_admin_repository.dart';
import 'disk_repository_impl.dart';
import 'file_admin_parsers.dart';
import 'file_parsers.dart';
import 'matters_repository_impl.dart';

const _monitoringHeader = 'X-Monitoring-Token';

class FilesAdminRepositoryImpl implements FilesAdminRepository {
  FilesAdminRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<Object?> _get(String path, [Map<String, String>? query]) async =>
      fileJson(await _api.get('$mattersBase$path', queryParameters: query));

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> headers = const {},
  }) async => fileJson(
    await _api.send(
      method,
      '$mattersBase$path',
      body: body,
      headers: headers,
      timeout: fileSlow,
    ),
  );

  @override
  Future<AuditPage> audit(
    AuditFilter filter, {
    int limit = 100,
    int offset = 0,
  }) async => parseAudit(
    await _get('/audit', {
      'matterId': ?filter.matterId,
      'userId': ?filter.userId?.toString(),
      if (filter.actions.isNotEmpty) 'action': filter.actions.join(','),
      if (filter.query.isNotEmpty) 'q': filter.query,
      'limit': '$limit',
      if (offset > 0) 'offset': '$offset',
    }),
  );

  @override
  Future<MonitoringPass> unlock(String password) async => parsePass(
    await _send('POST', '/stats/unlock', body: {'password': password}),
  );

  @override
  Future<FilesStats> stats(String token) async => parseStats(
    await _send('GET', '/stats', headers: {_monitoringHeader: token}),
  );

  @override
  Future<void> rebuildTree(String token) =>
      _send('POST', '/stats/tree/rebuild', headers: {_monitoringHeader: token});

  @override
  Future<int> erase(TrashItem item) async => fileInt(
    fileMap(
      await _send(
        'DELETE',
        '/trash/${item.folder ? 'folder' : 'document'}'
            '/${fileSegment(item.id)}/erase',
      ),
    )['bytes'],
  );

  @override
  Future<AddinReport> addins() async =>
      parseAddins(await _get('/admin/addin-clients', const {'days': '30'}));

  @override
  Future<MailRules> mailRules() async =>
      parseMailRules(await _get('/mail/rules'));

  @override
  Future<void> saveMailRule(MailRuleDraft draft) {
    final id = draft.id;
    final body = <String, dynamic>{
      'match': draft.match,
      'subject': draft.subject,
      'matterId': draft.matterId,
    };
    return id == null
        ? _send(
            'POST',
            '/mail/rules',
            body: {
              ...body,
              'folderId': draft.folderId,
              'scope': draft.shared ? 'shared' : 'personal',
            },
          )
        : _send(
            'PATCH',
            '/mail/rules/${fileSegment(id)}',
            body: {
              ...body,
              if (draft.folderId case final folder?)
                'folderId': folder
              else
                'clearFolder': true,
            },
          );
  }

  @override
  Future<void> switchMailRule(String id, {required bool on}) =>
      _send('PATCH', '/mail/rules/${fileSegment(id)}', body: {'enabled': on});

  @override
  Future<void> deleteMailRule(String id) =>
      _send('DELETE', '/mail/rules/${fileSegment(id)}');

  @override
  Future<void> autofile({required bool on}) =>
      _send('PUT', '/mail/autofile', body: {'enabled': on});

  @override
  Future<FolderTemplate> template() async =>
      parseTemplate(await _get('/settings/template'));

  @override
  Future<void> saveTemplate(List<String> folders) =>
      _send('PUT', '/settings/template', body: {'folders': folders});

  @override
  Future<void> resetTemplate() => _send('DELETE', '/settings/template');

  @override
  Future<List<DuplicateGroup>> duplicates(String matterId) async =>
      parseDuplicates(
        await _get('/matters/${fileSegment(matterId)}/duplicates'),
      );

  @override
  Future<MailOrganized> organizeMail(String matterId, String folderId) async =>
      parseOrganized(
        await _send(
          'POST',
          '/matters/${fileSegment(matterId)}/mail/organize',
          body: {'folderId': folderId},
        ),
      );

  @override
  Future<AttachmentSaved> saveAttachment(
    String documentId,
    int index,
    String? folderId,
  ) async => parseSaved(
    await _send(
      'POST',
      '/documents/${fileSegment(documentId)}/email/$index/save',
      body: {'folderId': folderId},
    ),
  );
}
