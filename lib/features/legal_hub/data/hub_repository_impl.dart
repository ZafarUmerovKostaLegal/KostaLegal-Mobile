import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/hub_layout.dart';
import '../domain/hub_logic.dart';
import '../domain/hub_models.dart';
import '../domain/hub_repository.dart';
import 'hub_parsers.dart';

const _base = '/api/v1/legal-hub';
const _slow = Duration(minutes: 2);

class HubRepositoryImpl implements HubRepository {
  HubRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<Object?> _json(Future<http.Response> request) async =>
      jsonDecode(utf8.decode((await request).bodyBytes));

  Future<HubTask> _task(Future<http.Response> request) async =>
      parseHubTask(await _json(request)) ??
      (throw const ServerException('Сервер вернул неполную задачу'));

  Future<HubDetail> _detail(Future<http.Response> request) async =>
      parseHubDetail(await _json(request)) ??
      (throw const ServerException('Сервер вернул неполную задачу'));

  String _path(String id) => '$_base/tasks/${Uri.encodeComponent(id)}';

  String _check(String id, String checkId) =>
      '${_path(id)}/checks/${Uri.encodeComponent(checkId)}';

  String _file(String id, String fileId) =>
      '${_path(id)}/files/${Uri.encodeComponent(fileId)}';

  String _access(String teamId) =>
      '$_base/teams/${Uri.encodeComponent(teamId)}/temp-access';

  Future<List<HubTask>> _tasks(String view) async => parseHubTasks(
    await _json(_api.get('$_base/tasks', queryParameters: {'view': view})),
  );

  @override
  Future<List<HubTask>> tasks() async {
    try {
      return await _tasks('team');
    } on ServerException {
      return _tasks('mine');
    }
  }

  @override
  Future<HubBoard> board() async {
    final raw = await _json(_api.get('$_base/board'));
    return (
      columns: parseHubColumns(raw, hubColumns),
      layout: parseHubLayout(hubMap(raw)['folders']),
    );
  }

  Future<Map<Object?, Object?>> _boardPart(String name) async =>
      hubMap(hubMap(await _json(_api.get('$_base/board')))[name]);

  @override
  Future<HubLayout> saveLayout(HubLayout layout) async {
    final saved = await _boardPart('folders');
    final known = {
      for (final row in hubRows(saved['folders']).reversed.map(hubMap))
        row['id']: row,
    };
    return parseHubLayout(
      await _json(
        _api.put(
          '$_base/board/folders',
          body: {
            'hideLocked': saved['hideLocked'] == true,
            'sidebarOrder': hubRows(saved['sidebarOrder']),
            'archivedClients': hubRows(saved['archivedClients']),
            'archivedProjects': layout.archived.toList(),
            'folders': [
              for (final folder in layout.folders)
                {
                  'id': folder.id,
                  'name': folder.name,
                  'color': folder.color.name,
                  'projectIds': folder.projectIds,
                  'collapsed': folder.collapsed,
                  'clientOrder': hubRows(known[folder.id]?['clientOrder']),
                },
            ],
          },
        ),
      ),
    );
  }

  @override
  Future<List<HubColumn>> saveColumns(List<HubColumn> columns) async {
    final saved = await _boardPart('columns');
    final result = await _json(
      _api.put(
        '$_base/board/columns',
        body: {
          'custom': [
            for (final column in columns)
              if (isHubCustomColumn(column))
                {'id': column.id, 'title': column.label},
          ],
          'order': [for (final column in columns) column.id],
          'collapsed': hubRows(saved['collapsed']),
        },
      ),
    );
    return parseHubColumns({'columns': result}, hubColumns);
  }

  @override
  Future<List<HubTeam>> teams() async =>
      parseHubTeams(await _json(_api.get('$_base/teams')));

  @override
  Future<HubStats> stats() async =>
      parseHubStats(await _json(_api.get('$_base/stats')));

  @override
  Future<List<HubMatter>> matters() async => parseHubMatters(
    await _json(_api.get('/api/v1/time-tracking/projects-for-expenses')),
  );

  @override
  Future<List<HubPerson>> colleagues() async =>
      parseHubPeople(await _json(_api.get('/api/v1/users/colleagues')));

  @override
  Future<HubDay> day(DateTime day) async {
    final date = hubYmd(day);
    final offset = DateTime(day.year, day.month, day.day, 12).timeZoneOffset;
    final time = _json(
      _api.get(
        '/api/v1/time-tracking/teams/mine/daily',
        queryParameters: {'date': date},
      ),
    ).then<Object?>((value) => value, onError: (_) => null);
    final hub = await _json(
      _api.get(
        '$_base/daily',
        queryParameters: {'date': date, 'tz': '${offset.inMinutes}'},
      ),
    );
    final entries = await time;
    return (people: parseHubDay(hub, entries), timeDenied: entries == null);
  }

  Map<String, Object?> _assignees(List<HubPerson> people) => {
    'assignees': [
      for (final person in people)
        {'userId': person.id, 'name': person.name, 'code': person.code},
    ],
    'assigneeUserId': people.first.id,
    'assigneeName': people.first.name,
    'assigneeCode': people.first.code,
  };

  @override
  Future<HubTask> create(HubDraft draft) => _task(
    _api.post(
      '$_base/tasks',
      body: {
        'title': draft.title.trim(),
        'description': draft.instructions.trim(),
        'instructions': draft.instructions.trim(),
        'status': 'todo',
        'boardColumn': 'todo',
        'priority': draft.priority.name,
        'projectId': draft.matter?.id ?? '',
        'projectLabel': draft.matter?.label ?? '',
        'approval': draft.approval,
        'dueOn': _ymd(draft.dueOn),
        'internalOn': _ymd(draft.internalOn),
        ..._assignees(draft.assignees),
        if (draft.reviewers.isNotEmpty) ...{
          'reviewers': [for (final person in draft.reviewers) person.id],
          'reviewerUserId': draft.reviewers.first.id,
        },
      },
    ),
  );

  String? _ymd(DateTime? day) => day == null ? null : hubYmd(day);

  @override
  Future<HubDetail> detail(String id) => _detail(_api.get(_path(id)));

  Map<String, Object?> _body(HubPatch patch) => switch (patch) {
    HubTextPatch(:final title, :final instructions) => {
      'title': ?title,
      'instructions': ?instructions,
    },
    HubFlagsPatch(:final priority, :final important, :final archived) => {
      'priority': ?priority?.name,
      'important': ?important,
      'archived': ?archived,
    },
    HubMatterPatch(:final matter) => {
      'projectId': matter.id,
      'projectLabel': matter.label,
    },
    HubAssigneesPatch(:final people) => _assignees(people),
    HubReviewersPatch(:final ids) => {
      'reviewers': ids,
      if (ids.isEmpty) 'clearReviewer': true else 'reviewerUserId': ids.first,
    },
    HubDatePatch(:final kind, :final day) => {
      ...switch ((kind, day)) {
        (HubDate.internal, null) => {'clearInternalOn': true},
        (HubDate.internal, final value?) => {'internalOn': hubYmd(value)},
        (HubDate.review, null) => {'clearReviewOn': true},
        (HubDate.review, final value?) => {'reviewOn': hubYmd(value)},
        (HubDate.client, null) => {'clearDueOn': true},
        (HubDate.client, final value?) => {'dueOn': hubYmd(value)},
      },
      'notifyDates': true,
    },
    HubMovePatch(:final column) => {
      'boardColumn': column,
      'status': ?hubStatusOf(column),
    },
  };

  @override
  Future<HubTask> patch(String id, HubPatch patch) =>
      _task(_api.patch(_path(id), body: _body(patch)));

  @override
  Future<HubDetail> act(
    String id,
    HubAction action, {
    String comment = '',
    int? userId,
  }) => _detail(
    _api.post(
      '${_path(id)}/action',
      body: {
        'action': hubActionKey(action),
        if (comment.isNotEmpty) 'comment': comment,
        'userId': ?userId,
      },
    ),
  );

  @override
  Future<HubDetail> remind(String id) =>
      _detail(_api.post('${_path(id)}/remind'));

  @override
  Future<HubDetail> comment(String id, String text) =>
      _detail(_api.post('${_path(id)}/comments', body: {'text': text}));

  @override
  Future<HubDetail> upload(
    String id,
    List<HubLocalFile> files, {
    String checkId = '',
    String commentId = '',
  }) => _detail(
    _api.multipart(
      'POST',
      '${_path(id)}/files',
      fields: {
        'unpack': 'true',
        if (checkId.isNotEmpty) 'check_id': checkId,
        if (commentId.isNotEmpty) 'comment_id': commentId,
      },
      files: [
        for (final file in files)
          (field: 'files', path: file.path, name: file.name),
      ],
      timeout: _slow,
    ),
  );

  @override
  Future<void> deleteFile(String id, String fileId) =>
      _api.delete(_file(id, fileId));

  @override
  Future<HubContent> download(String id, HubFile file) async {
    final response = await _api.getBinary(_file(id, file.id), timeout: _slow);
    return (name: file.name, bytes: response.bodyBytes);
  }

  @override
  Future<HubArchive> archive(String id, HubFile file) async => parseHubArchive(
    await _json(_api.get('${_file(id, file.id)}/archive', timeout: _slow)),
  );

  @override
  Future<HubContent> archiveEntry(
    String id,
    HubFile file,
    HubArchiveEntry entry,
  ) async {
    final response = await _api.getBinary(
      '${_file(id, file.id)}/archive/${entry.index}',
      timeout: _slow,
    );
    return (name: entry.name, bytes: response.bodyBytes);
  }

  @override
  Future<HubDetail> addCheck(String id, String label) =>
      _detail(_api.post('${_path(id)}/checks', body: {'label': label}));

  @override
  Future<HubDetail> patchCheck(
    String id,
    String checkId, {
    bool? done,
    String? label,
  }) => _detail(
    _api.patch(_check(id, checkId), body: {'done': ?done, 'label': ?label}),
  );

  @override
  Future<HubDetail> deleteCheck(String id, String checkId) =>
      _detail(_api.delete(_check(id, checkId)));

  @override
  Future<HubDetail> addNote(String id, String checkId, String text) =>
      _detail(_api.post('${_check(id, checkId)}/notes', body: {'text': text}));

  @override
  Future<HubDetail> deleteNote(String id, String checkId, String noteId) =>
      _detail(
        _api.delete(
          '${_check(id, checkId)}/notes/${Uri.encodeComponent(noteId)}',
        ),
      );

  @override
  Future<void> grantAccess(String teamId, HubPerson person, DateTime until) =>
      _api.post(
        _access(teamId),
        body: {
          'userId': person.id,
          'userName': person.name,
          'userEmail': person.email,
          'expiresOn': hubYmd(until),
        },
      );

  @override
  Future<void> revokeAccess(String teamId, String grantId) =>
      _api.delete('${_access(teamId)}/${Uri.encodeComponent(grantId)}');
}
