import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/tt_duplicates.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../../domain/tt_projects_logic.dart';
import 'tt_duplicates_parser.dart';
import 'tt_projects_parser.dart';

const _base = '/api/v1/time-tracking';
const _slow = Duration(seconds: 40);
const _budgetChunk = 40;
const _notFoundMark = 'не найден: возможно';

class TtProjectsGateway implements TtProjectsRepository {
  TtProjectsGateway({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<Object?> _json(Future<http.Response> request) async {
    try {
      final body = utf8.decode((await request).bodyBytes);
      return body.trim().isEmpty ? null : jsonDecode(body);
    } on ServerException catch (e) {
      throw ServerException(projectProblemText(e.message));
    }
  }

  T _require<T>(T? value) =>
      value ?? (throw const ServerException('Сервер прислал неполный ответ'));

  String _client(String id) => '$_base/clients/${Uri.encodeComponent(id)}';

  String _contacts(String clientId) => '${_client(clientId)}/contacts';

  String _projects(String clientId) => '${_client(clientId)}/projects';

  String _project(String clientId, String id) =>
      '${_projects(clientId)}/${Uri.encodeComponent(id)}';

  String _access(int userId) => '$_base/users/$userId/project-access';

  @override
  Future<List<ClientInfo>> clients() async => parseClients(
    await _json(
      _api.get(
        '$_base/clients',
        queryParameters: const {'includeArchived': 'true'},
      ),
    ),
  );

  @override
  Future<ClientInfo> createClient(ClientDraft draft) async => _require(
    parseClient(
      await _json(_api.post('$_base/clients', body: clientBody(draft))),
    ),
  );

  @override
  Future<ClientInfo> updateClient(String id, ClientDraft draft) async =>
      _require(
        parseClient(
          await _json(_api.patch(_client(id), body: clientBody(draft))),
        ),
      );

  @override
  Future<void> setClientArchived(String id, bool archived) => _json(
    _api.patch(
      _client(id),
      body: {'isArchived': archived, 'is_archived': archived},
    ),
  );

  @override
  Future<void> deleteClient(String id) => _json(_api.delete(_client(id)));

  @override
  Future<List<ClientContact>> contacts(String clientId) async =>
      parseContacts(await _json(_api.get(_contacts(clientId))));

  @override
  Future<void> saveContact(String clientId, ClientContact contact) {
    final body = {
      'name': contact.name.trim(),
      'phone': contact.phone.trim().isEmpty ? null : contact.phone.trim(),
      'email': contact.email.trim().isEmpty ? null : contact.email.trim(),
    };
    return _json(
      contact.id.isEmpty
          ? _api.post(_contacts(clientId), body: body)
          : _api.patch(
              '${_contacts(clientId)}/${Uri.encodeComponent(contact.id)}',
              body: body,
            ),
    );
  }

  @override
  Future<void> deleteContact(String clientId, String contactId) => _json(
    _api.delete('${_contacts(clientId)}/${Uri.encodeComponent(contactId)}'),
  );

  @override
  Future<List<ProjectInfo>> projects() async => parseProjectList(
    await _json(
      _api.get(
        '$_base/projects',
        queryParameters: const {
          'includeArchived': 'true',
          'includeBudgetMetrics': 'false',
        },
        timeout: _slow,
      ),
    ),
  );

  @override
  Future<ProjectInfo> project(String clientId, String projectId) async =>
      _require(
        parseProject(await _json(_api.get(_project(clientId, projectId)))),
      );

  @override
  Stream<Map<String, ProjectBudgetUse>> budgets(
    List<String> projectIds,
  ) async* {
    for (var start = 0; start < projectIds.length; start += _budgetChunk) {
      yield parseBudgets(
        await _json(
          _api.get(
            '$_base/projects/budget-metrics',
            queryParameters: {
              'ids': projectIds.skip(start).take(_budgetChunk).join(','),
            },
            timeout: _slow,
          ),
        ),
      );
    }
  }

  @override
  Future<ProjectInfo> createProject(
    String clientId,
    ProjectForm form, {
    required List<NewProjectMember> members,
    required List<String> tasks,
  }) async => _require(
    parseProject(
      await _json(
        _api.post(
          _projects(clientId),
          body: {
            ...projectBody(form),
            'initialTaskNames': tasks,
            if (members.isNotEmpty)
              if (form.personalRates)
                'initialProjectAccessMembers': [
                  for (final member in members)
                    {
                      'authUserId': member.id,
                      'billableHourlyAmount': ?member.rate,
                    },
                ]
              else
                'initialTimeTrackingUserAuthIds': [
                  for (final member in members) member.id,
                ],
          },
        ),
      ),
    ),
  );

  @override
  Future<ProjectInfo> updateProject(
    ProjectInfo project,
    ProjectForm form,
  ) async {
    final body = projectBody(form)..remove('reportVisibility');
    if (form.currency == project.currency) body.remove('currency');
    return _require(
      parseProject(
        await _json(
          _api.patch(_project(project.clientId, project.id), body: body),
        ),
      ),
    );
  }

  @override
  Future<void> setProjectArchived(ProjectInfo project, bool archived) => _json(
    _api.patch(
      _project(project.clientId, project.id),
      body: {
        'isArchived': archived,
        'is_archived': archived,
        if (archived) ...{
          'isPaused': false,
          'is_paused': false,
        } else
          'endDate': null,
      },
    ),
  );

  @override
  Future<void> setProjectPaused(ProjectInfo project, bool paused) => _json(
    _api.patch(
      _project(project.clientId, project.id),
      body: {'isPaused': paused, 'is_paused': paused},
    ),
  );

  @override
  Future<void> deleteProject(ProjectInfo project) =>
      _json(_api.delete(_project(project.clientId, project.id)));

  @override
  Future<ProjectInfo> duplicateProject(
    ProjectInfo project,
    List<int> memberIds,
  ) async => _require(
    parseProject(
      await _json(
        _api.post(
          _projects(project.clientId),
          body: duplicateBody(project, memberIds),
        ),
      ),
    ),
  );

  @override
  Future<List<ProjectMember>> members(String projectId) async => parseMembers(
    await _json(
      _api.get(
        '$_base/projects/${Uri.encodeComponent(projectId)}'
        '/time-tracking-assignees',
      ),
    ),
  );

  Future<Set<String>> _projectIds(int userId) async {
    final raw = await _json(_api.get(_access(userId)));
    final ids = raw is Map ? raw['projectIds'] ?? raw['project_ids'] : null;
    if (ids is! List) {
      throw const ServerException('Не удалось прочитать доступы сотрудника');
    }
    return {
      for (final id in ids)
        if ('$id'.trim().isNotEmpty) '$id'.trim(),
    };
  }

  @override
  Future<void> addMember(String projectId, int userId, {double? rate}) async {
    final ids = await _projectIds(userId);
    await _json(
      _api.put(
        _access(userId),
        body: {
          'projectIds': [
            ...{...ids, projectId},
          ],
          if (rate != null)
            'projectBillableHourlyAmountsByProjectId': {
              projectId: amountText(rate),
            },
        },
      ),
    );
  }

  @override
  Future<void> removeMember(String projectId, int userId) async {
    final ids = await _projectIds(userId);
    if (!ids.remove(projectId)) return;
    await _json(_api.put(_access(userId), body: {'projectIds': ids.toList()}));
  }

  String _tasks(ProjectInfo project) =>
      '${_project(project.clientId, project.id)}/tasks';

  Future<Map<String, dynamic>?> _registration(ProjectInfo project) async {
    for (final row in projectRows(await _json(_api.get(_tasks(project))))) {
      if ('${row['name']}'.trim().toLowerCase() ==
          registrationTask.toLowerCase()) {
        return row;
      }
    }
    return null;
  }

  @override
  Future<bool?> flatRegistration(ProjectInfo project) async {
    final task = await _registration(project);
    if (task == null) return null;
    final mode = '${task['billing_mode'] ?? task['billingMode']}'.toLowerCase();
    return const {'flat_fee', 'flat', 'fixed', 'fixed_fee'}.contains(mode);
  }

  @override
  Future<void> setFlatRegistration(ProjectInfo project, bool flat) async {
    final task = await _registration(project);
    if (task == null) return;
    await _json(
      _api.patch(
        '${_tasks(project)}/${Uri.encodeComponent('${task['id']}')}',
        body: {
          'billingMode': flat ? 'flat_fee' : 'hourly',
          'flatFeeAmount': flat ? registrationFee : null,
          'flatFeeCurrency': flat ? registrationCurrency : null,
        },
      ),
    );
  }

  @override
  Future<ProjectDashboard?> dashboard(
    ProjectInfo project, {
    required String from,
    required String to,
  }) async {
    try {
      return parseDashboard(
        await _json(
          _api.get(
            '${_project(project.clientId, project.id)}/dashboard',
            queryParameters: {'dateFrom': from, 'dateTo': to},
            timeout: _slow,
          ),
        ),
      );
    } on ServerException catch (e) {
      if (e.message.contains(_notFoundMark)) return null;
      rethrow;
    }
  }

  String _ref(ProjectRef ref) => _project(ref.clientId, ref.projectId);

  @override
  Future<List<DuplicateGroup>> duplicates(
    ProjectRef project, {
    required String from,
    required String to,
  }) async => parseDuplicateGroups(
    await _json(
      _api.get(
        '${_ref(project)}/duplicate-time-entries',
        queryParameters: {'dateFrom': from, 'dateTo': to},
        timeout: _slow,
      ),
    ),
  );

  @override
  Future<ArchiveResult> archiveDuplicates(
    ProjectRef project,
    List<(DuplicateGroup, DuplicateEntry)> entries,
  ) async => parseArchiveResult(
    await _json(
      _api.post(
        '${_ref(project)}/duplicate-time-entries/archive',
        body: {
          'entries': [
            for (final (group, entry) in entries)
              {
                'authUserId': entry.userId,
                'entryId': entry.id,
                'duplicateGroupId': group.id,
                'userName': entry.userName,
                'taskName': entry.taskName,
              },
          ],
        },
      ),
    ),
  );

  @override
  Future<List<ArchivedEntry>> archivedEntries(ProjectRef project) async =>
      parseArchivedEntries(
        await _json(_api.get('${_ref(project)}/archived-time-entries')),
      );

  @override
  Future<void> restoreEntry(ProjectRef project, String archiveId) => _json(
    _api.post(
      '${_ref(project)}/archived-time-entries'
      '/${Uri.encodeComponent(archiveId)}/restore',
    ),
  );
}
