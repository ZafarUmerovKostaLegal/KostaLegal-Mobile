import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/legal_hub/data/hub_parsers.dart';
import 'package:kosta_legal/features/legal_hub/data/hub_repository_impl.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_layout.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_logic.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_models.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

const _row = {
  'id': 't/1',
  'title': 'Договор',
  'status': 'associate',
  'boardColumn': 'associate',
  'priority': 'high',
  'projectId': 'p1',
  'projectLabel': 'Альфа',
  'assignees': [
    {'userId': 7, 'name': 'Мария', 'code': 'МС'},
  ],
  'reviewers': [
    {'userId': 8, 'approved': true},
    {'userId': 9},
  ],
  'dueOn': '2026-03-10',
  'important': true,
  'checkTotal': 2,
  'checkDone': 1,
  'actions': ['approve', 'return', 'unknown'],
  'comments': [
    {
      'id': 'c',
      'text': 'Да',
      'author': 'Мария',
      'authorUserId': 7,
      'createdAt': '2026-03-01T05:00:00+00:00',
    },
    {'id': 'broken'},
  ],
  'files': [
    {'id': 'f', 'name': 'a.pdf', 'size': '12 KB', 'commentId': 'c'},
  ],
  'checks': [
    {
      'id': 'k',
      'label': 'Проверить',
      'done': true,
      'notes': [
        {'id': 'n', 'text': 'Готово'},
      ],
    },
  ],
  'history': [
    {'id': 'e', 'kind': 'created', 'actor': 'Мария'},
  ],
  'archives': [
    {
      'name': 'a.zip',
      'unpacked': 3,
      'skipped': ['b.exe'],
    },
  ],
};

void main() {
  test('a task is read in full', () {
    final detail = parseHubDetail(_row)!;
    final task = detail.task;
    expect(task.priority, HubPriority.high);
    expect(task.dueOn, DateTime(2026, 3, 10));
    expect(task.assignees.single.code, 'МС');
    expect(task.reviewers, const [
      HubReviewer(8, approved: true),
      HubReviewer(9),
    ]);
    expect(detail.actions, {HubAction.approve, HubAction.returned});
    expect(
      detail.comments.single.createdAt,
      DateTime.utc(2026, 3, 1, 5).toLocal(),
    );
    expect(detail.files.single.size, '12 КБ');
    expect(detail.checks.single.notes, const [HubNote('n', 'Готово')]);
    expect(detail.history.single.kind, 'created');
    expect(
      detail.uploadNotes.single,
      'Из архива «a.zip» добавлено файлов: 3. Не добавлены: b.exe',
    );
  });

  test('old rows with one assignee and one reviewer are read', () {
    final task = parseHubTask(const {
      'id': 'a',
      'title': 'Т',
      'assigneeUserId': 7,
      'assigneeName': 'Мария',
      'reviewerUserId': 8,
      'priority': '?',
    })!;
    expect(task.assignees.single.name, 'Мария');
    expect(task.reviewers, const [HubReviewer(8)]);
    expect(task.priority, HubPriority.normal);
    expect(parseHubDetail(const {'id': 'a', 'title': 'Т'})!.actions, isNull);
    expect(
      parseHubTasks(const {
        'items': [
          null,
          {'id': 'x'},
        ],
      }),
      isEmpty,
    );
  });

  test('columns use the saved order and custom names', () {
    final columns = parseHubColumns(const {
      'columns': {
        'order': ['custom-1', 'done', 'missing'],
        'custom': [
          {'id': 'custom-1', 'title': 'Суд'},
        ],
      },
    }, hubColumns);
    expect(columns.take(3).map((column) => column.id), [
      'custom-1',
      'done',
      'todo',
    ]);
    expect(columns.first.label, 'Суд');
    expect(columns, hasLength(hubColumns.length + 1));
    expect(parseHubColumns(null, hubColumns), hubColumns);
  });

  group('requests', () {
    late List<http.Request> requests;
    late Object? Function(http.Request request) answer;
    late HubRepositoryImpl repository;
    final failing = <String>{};

    setUp(() {
      requests = [];
      failing.clear();
      answer = (_) => _row;
      repository = HubRepositoryImpl(
        apiClient: ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://example.test',
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response.bytes(
              utf8.encode(jsonEncode(answer(request))),
              failing.any('${request.url}'.contains) ? 403 : 200,
            );
          }),
        ),
      );
    });

    String line() => '${requests.last.method} ${requests.last.url.path}';
    Object? body() => jsonDecode(requests.last.body);

    const board = {
      'columns': {
        'custom': [
          {'id': 'c-1', 'title': 'Суд'},
        ],
        'order': ['c-1'],
        'collapsed': ['done', 'hold'],
      },
      'folders': {
        'hideLocked': true,
        'folders': [
          {
            'id': 'f1',
            'name': 'Споры',
            'color': 'warning',
            'projectIds': ['p1', 'p2'],
            'collapsed': true,
            'clientOrder': ['Ромашка'],
          },
          {
            'id': 'f2',
            'color': '?',
            'projectIds': ['p2', 'p3'],
          },
          {'id': 'f1'},
        ],
        'sidebarOrder': [
          {'type': 'client', 'name': 'Ромашка'},
        ],
        'archivedClients': ['Лютик'],
        'archivedProjects': ['p9'],
      },
    };

    test('folders are read once each and share no projects', () async {
      answer = (_) => board;
      final result = await repository.board();
      expect(line(), 'GET /api/v1/legal-hub/board');
      expect(result.columns.first.label, 'Суд');
      expect(result.layout.folders.map((row) => row.id), ['f1', 'f2']);
      expect(result.layout.folders.first.color, HubFolderColor.warning);
      expect(result.layout.folders.first.collapsed, isTrue);
      expect(result.layout.folders.last.projectIds, ['p3']);
      expect(result.layout.archived, {'p9'});
    });

    test('saving folders keeps what only the web can change', () async {
      answer = (request) =>
          request.method == 'GET' ? board : jsonDecode(request.body);
      final layout = parseHubLayout(board['folders']);
      final saved = await repository.saveLayout(
        layout.move('p3', 'f1').archive('p9', false),
      );
      expect(line(), 'PUT /api/v1/legal-hub/board/folders');
      expect(body(), {
        'hideLocked': true,
        'sidebarOrder': [
          {'type': 'client', 'name': 'Ромашка'},
        ],
        'archivedClients': ['Лютик'],
        'archivedProjects': isEmpty,
        'folders': [
          {
            'id': 'f1',
            'name': 'Споры',
            'color': 'warning',
            'projectIds': ['p1', 'p2', 'p3'],
            'collapsed': true,
            'clientOrder': ['Ромашка'],
          },
          {
            'id': 'f2',
            'name': '',
            'color': 'slate',
            'projectIds': isEmpty,
            'collapsed': false,
            'clientOrder': isEmpty,
          },
        ],
      });
      expect(saved.folderOf('p3')!.id, 'f1');
    });

    test('saving columns keeps the ones folded on the web', () async {
      answer = (request) =>
          request.method == 'GET' ? board : jsonDecode(request.body);
      final saved = await repository.saveColumns([
        hubColumns.first,
        (id: 'c-2', label: 'Архив'),
      ]);
      expect(line(), 'PUT /api/v1/legal-hub/board/columns');
      expect(body(), {
        'custom': [
          {'id': 'c-2', 'title': 'Архив'},
        ],
        'order': ['todo', 'c-2'],
        'collapsed': ['done', 'hold'],
      });
      expect(saved.take(2).map((column) => column.id), ['todo', 'c-2']);
    });

    test('archive contents are listed and opened by index', () async {
      answer = (_) => const {
        'supported': true,
        'entries': [
          {'index': 3, 'path': 'Суд/иск.pdf', 'size': 10},
          {'index': 1, 'path': 'Суд', 'dir': true},
          {'index': 2, 'path': '__MACOSX/x'},
          {'index': 0, 'path': 'Акт.docx', 'size': 5, 'encrypted': true},
        ],
      };
      const file = HubFile(id: 'f/1', name: 'a.zip');
      final archive = await repository.archive('t', file);
      expect(requests.last.url.path, endsWith('/tasks/t/files/f%2F1/archive'));
      expect(archive.entries.map((row) => row.name), ['Акт.docx', 'иск.pdf']);
      expect(archive.entries.first.locked, isTrue);
      expect(archive.entries.last.folder, 'Суд');
      final content = await repository.archiveEntry(
        't',
        file,
        archive.entries.last,
      );
      expect(requests.last.url.path, endsWith('/archive/3'));
      expect(content.name, 'иск.pdf');
      answer = (_) => const {'supported': false, 'reason': 'Архив повреждён'};
      expect((await repository.archive('t', file)).problem, 'Архив повреждён');
      expect(parseHubArchive(null).problem, isNotEmpty);
    });

    test('without a team only own tasks are read', () async {
      failing.add('view=team');
      answer = (_) => {
        'items': [_row],
      };
      expect((await repository.tasks()).single.title, 'Договор');
      expect(requests.map((request) => request.url.queryParameters['view']), [
        'team',
        'mine',
      ]);
    });

    test('teams, stats and projects', () async {
      answer = (_) => {
        'teams': [
          {
            'id': 't1',
            'name': 'Команда',
            'canManage': true,
            'members': [
              {'id': 7, 'name': 'Мария', 'lead': true},
            ],
            'temps': [
              {'id': 'g', 'userId': 30, 'name': 'Гость', 'active': true},
              {'id': 'h', 'userId': 31, 'name': 'Был', 'active': false},
            ],
          },
        ],
      };
      final team = (await repository.teams()).single;
      expect(team.members.single.lead, isTrue);
      expect(team.grants.single.person.id, 30);

      answer = (_) => {
        'totals': {'open': 5, 'overdue': 2},
        'people': [
          {'userId': 7, 'open': 3},
        ],
        'projects': [
          {
            'id': 'p1',
            'name': 'Альфа',
            'stage': 'review',
            'total': 4,
            'done': 1,
            'nextDue': '2026-04-01',
          },
        ],
      };
      final stats = await repository.stats();
      expect(line(), 'GET /api/v1/legal-hub/stats');
      expect(stats.totals.open, 5);
      expect(stats.people[7]!.open, 3);
      expect(stats.projects.single.stage, HubStage.review);

      answer = (_) => [
        {'id': 'b', 'name': 'Бета', 'clientName': 'ООО'},
        {'id': 'a', 'name': 'Альфа'},
        {'id': 'c', 'name': 'Старый', 'isArchived': true},
      ];
      expect((await repository.matters()).map((matter) => matter.label), [
        'Альфа',
        'Бета · ООО',
      ]);
    });

    test('a day joins tasks with logged time', () async {
      answer = (request) => request.url.path.contains('time-tracking')
          ? {
              'people': [
                {
                  'authUserId': 7,
                  'entries': [
                    {'id': 1, 'hours': '1.50', 'projectName': 'Альфа'},
                  ],
                },
              ],
            }
          : {
              'people': [
                {
                  'userId': 7,
                  'name': 'Мария',
                  'events': [
                    {'id': 'e', 'kind': 'created', 'taskId': 't'},
                  ],
                },
              ],
            };
      final day = await repository.day(DateTime(2026, 3, 5));
      expect(day.timeDenied, isFalse);
      expect(day.people.single.hours, 1.5);
      expect(day.people.single.events.single.taskId, 't');
      final hub = requests.firstWhere(
        (request) => request.url.path == '/api/v1/legal-hub/daily',
      );
      expect(hub.url.queryParameters['date'], '2026-03-05');
      expect(
        hub.url.queryParameters['tz'],
        '${DateTime(2026, 3, 5, 12).timeZoneOffset.inMinutes}',
      );

      failing.add('time-tracking');
      final denied = await repository.day(DateTime(2026, 3, 6));
      expect(denied.timeDenied, isTrue);
      expect(denied.people, hasLength(1));
    });

    test('a new task carries people, dates and the project', () async {
      await repository.create(
        HubDraft(
          title: ' Договор ',
          matter: const HubMatter(id: 'p1', name: 'Альфа', client: 'ООО'),
          dueOn: DateTime(2026, 3, 9),
          assignees: const [HubPerson(id: 7, name: 'Мария', code: 'М')],
          reviewers: const [HubPerson(id: 8, name: 'Борис')],
          approval: true,
        ),
      );
      expect(line(), 'POST /api/v1/legal-hub/tasks');
      final sent = body()! as Map;
      expect(sent['title'], 'Договор');
      expect(sent['projectLabel'], 'Альфа · ООО');
      expect(sent['dueOn'], '2026-03-09');
      expect(sent['assigneeUserId'], 7);
      expect(sent['reviewers'], [8]);
      expect(sent['approval'], isTrue);
    });

    test('edits send only what changed', () async {
      Future<Object?> sent(HubPatch patch) async {
        await repository.patch('t/1', patch);
        expect(line(), 'PATCH /api/v1/legal-hub/tasks/t%2F1');
        return body();
      }

      expect(await sent(const HubTextPatch(instructions: '')), {
        'instructions': '',
      });
      expect(await sent(const HubFlagsPatch(archived: true)), {
        'archived': true,
      });
      expect(await sent(const HubReviewersPatch([])), {
        'reviewers': <int>[],
        'clearReviewer': true,
      });
      expect(await sent(const HubReviewersPatch([9, 8])), {
        'reviewers': [9, 8],
        'reviewerUserId': 9,
      });
      expect(await sent(const HubDatePatch(HubDate.review, null)), {
        'clearReviewOn': true,
        'notifyDates': true,
      });
      expect(await sent(HubDatePatch(HubDate.client, DateTime(2026, 3, 9))), {
        'dueOn': '2026-03-09',
        'notifyDates': true,
      });
      expect(await sent(const HubMovePatch('hold')), {
        'boardColumn': 'hold',
        'status': 'wait',
      });
      expect(await sent(const HubMovePatch('custom-1')), {
        'boardColumn': 'custom-1',
      });
    });

    test('actions, comments and the checklist', () async {
      await repository.act('t', HubAction.returned, comment: 'Правки');
      expect(line(), 'POST /api/v1/legal-hub/tasks/t/action');
      expect(body(), {'action': 'return', 'comment': 'Правки'});
      await repository.act('t', HubAction.submit, userId: 8);
      expect(body(), {'action': 'submit', 'userId': 8});
      await repository.remind('t');
      expect(line(), 'POST /api/v1/legal-hub/tasks/t/remind');
      await repository.comment('t', 'Да');
      expect(body(), {'text': 'Да'});
      await repository.addCheck('t', 'Пункт');
      expect(body(), {'label': 'Пункт'});
      await repository.patchCheck('t', 'k', done: true);
      expect(line(), 'PATCH /api/v1/legal-hub/tasks/t/checks/k');
      expect(body(), {'done': true});
      await repository.addNote('t', 'k', 'Заметка');
      expect(line(), 'POST /api/v1/legal-hub/tasks/t/checks/k/notes');
      await repository.deleteNote('t', 'k', 'n');
      expect(line(), 'DELETE /api/v1/legal-hub/tasks/t/checks/k/notes/n');
      await repository.deleteCheck('t', 'k');
      expect(line(), 'DELETE /api/v1/legal-hub/tasks/t/checks/k');
      answer = (_) => <String, Object?>{};
      await expectLater(
        repository.detail('t'),
        throwsA(isA<ServerException>()),
      );
    });

    test('files', () async {
      final folder = Directory.systemTemp.createTempSync('hub');
      addTearDown(() => folder.deleteSync(recursive: true));
      final local = File('${folder.path}/a.zip')..writeAsStringSync('zip');
      await repository.upload('t', [
        (path: local.path, name: 'a.zip', size: 3),
      ], commentId: 'c1');
      expect(line(), 'POST /api/v1/legal-hub/tasks/t/files');
      final sent = requests.last.body;
      expect(sent, contains('name="files"; filename="a.zip"'));
      expect(sent, matches(RegExp(r'name="unpack"\s+true\s')));
      expect(sent, matches(RegExp(r'name="comment_id"\s+c1\s')));
      expect(sent, isNot(contains('check_id')));

      const file = HubFile(id: 'f', name: 'a.pdf');
      expect((await repository.download('t', file)).name, 'a.pdf');
      expect(line(), 'GET /api/v1/legal-hub/tasks/t/files/f');
      await repository.deleteFile('t', 'f');
      expect(line(), 'DELETE /api/v1/legal-hub/tasks/t/files/f');
    });

    test('temporary access', () async {
      const person = HubPerson(id: 30, name: 'Гость', email: 'g@example.test');
      await repository.grantAccess('t1', person, DateTime(2026, 3, 9));
      expect(line(), 'POST /api/v1/legal-hub/teams/t1/temp-access');
      expect(body(), {
        'userId': 30,
        'userName': 'Гость',
        'userEmail': 'g@example.test',
        'expiresOn': '2026-03-09',
      });
      await repository.revokeAccess('t1', 'g');
      expect(line(), 'DELETE /api/v1/legal-hub/teams/t1/temp-access/g');
    });
  });
}
