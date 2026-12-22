import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/features/todo/data/todo_parsers.dart';
import 'package:kosta_legal/features/todo/data/todo_repository_impl.dart';
import 'package:kosta_legal/features/todo/domain/todo_models.dart';
import 'package:kosta_legal/features/todo/domain/todo_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _board = {'id': 1, 'title': 'Д', 'columns': <Object>[]};

void main() {
  group('parsers', () {
    test('board is ordered by position and keeps archive flags', () {
      final board = parseTodoBoard({
        'id': 7,
        'title': 'Доска',
        'my_role': 'editor',
        'background_url':
            'https://x.uz/api/v1/media/api/v1/media/todo_board_backgrounds/a.png',
        'board_labels': [
          {'id': 2, 'title': 'b', 'color': '#fff', 'position': 1},
          {'id': 1, 'title': 'a', 'color': '#000', 'position': 0},
        ],
        'columns': [
          {'id': 2, 'title': 'Вторая', 'position': 1, 'is_archived': true},
          {
            'id': 1,
            'title': 'Первая',
            'position': 0,
            'is_collapsed': true,
            'cards': [
              {'id': 12, 'title': 'б', 'position': 1, 'is_archived': true},
              {
                'id': 11,
                'title': 'а',
                'position': 0,
                'due_at': '2026-03-12T13:00:00Z',
                'participant_user_ids': [4, '5', null],
                'attachments': [
                  {
                    'id': 1,
                    'original_filename': 'скан.PNG',
                    'mime_type': 'application/octet-stream',
                    'size_bytes': 2048,
                    'media_url': '/api/v1/media/todo/1.png',
                  },
                ],
              },
            ],
          },
        ],
      });
      expect(board.role, 'editor');
      expect(
        board.backgroundPath,
        '/api/v1/media/todo_board_backgrounds/a.png',
      );
      expect([for (final l in board.labels) l.id], [1, 2]);
      expect(board.activeColumns.single.id, 1);
      expect(board.activeColumns.single.collapsed, isTrue);
      final card = board.activeColumns.single.activeCards.single;
      expect(card.dueAt, DateTime.utc(2026, 3, 12, 13).toLocal());
      expect(card.participantIds, [4, 5]);
      expect(card.attachments.single.isImage, isTrue);
    });

    test(
      'legacy data in the card body is used when the API lists are empty',
      () {
        final body =
            'Описание\n\n$todoCardBodyMarker${jsonEncode({
              'labels': [
                {'id': 'x', 'name': 'Старая', 'color': 'red'},
              ],
              'dueDate': '2026-11-20',
              'checklist': [
                {'id': 'c', 'text': 'Пункт', 'done': true},
              ],
              'members': ['3'],
            })}';
        final card = parseTodoCard({'id': 1, 'title': 'т', 'body': body});
        expect(card.description, 'Описание');
        expect(card.labels.single.title, 'Старая');
        expect(card.labels.single.id, lessThan(0));
        expect(card.checklist.single.done, isTrue);
        expect(card.participantIds, [3]);
        expect(card.dueAt, DateTime(2026, 11, 20, 23, 59));
      },
    );

    test('broken legacy data stays visible as text', () {
      const raw = 'Текст$todoCardBodyMarker{broken';
      expect(splitTodoCardBody(raw).description, raw);
      expect(splitTodoCardBody(null).description, '');
    });

    test('media paths are normalised', () {
      expect(todoMediaPath(null), isNull);
      expect(
        todoMediaPath('todo_board_backgrounds/1/2/a.png'),
        '/api/v1/media/todo_board_backgrounds/1/2/a.png',
      );
      expect(todoMediaPath('api/v1/media/a.png'), '/api/v1/media/a.png');
      expect(todoMediaPath('/etc/passwd'), isNull);
    });

    test('events without a start time are skipped and html is stripped', () {
      final events = parseTodoEvents({
        'value': [
          {
            'id': 'b',
            'start': {'date': '2026-03-11'},
          },
          {
            'id': 'a',
            'subject': 'Созвон',
            'start': {
              'dateTime': '2026-03-11T09:00:00.0000000',
              'timeZone': 'UTC',
            },
            'body': {
              'content': '<style>p{}</style><p>Тема&nbsp;1</p><p>A &amp; B</p>',
            },
          },
        ],
      });
      expect(events.single.start, DateTime.utc(2026, 3, 11, 9).toLocal());
      expect(events.single.body, 'Тема 1\nA & B');
    });

    test('export name comes from the header and is safe', () {
      expect(todoExportName(null, 3), 'board-3.json');
      expect(todoExportName('attachment; filename="a/b.json"', 3), 'a_b.json');
      expect(
        todoExportName(
          "attachment; filename*=UTF-8''%D0%94%D0%BE%D1%81%D0%BA%D0%B0.json",
          3,
        ),
        'Доска.json',
      );
    });
  });

  group('repository', () {
    late _Api api;
    late TodoRepositoryImpl repository;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      api = _Api();
      repository = TodoRepositoryImpl(
        apiClient: api,
        preferences: await SharedPreferences.getInstance(),
      );
    });

    test('clearing the due date sends an explicit null', () async {
      await repository.patchCard(1, 2, TodoCardPatch(dueAt: () => null));
      expect(api.last, 'PATCH /api/v1/todos/boards/1/cards/2');
      expect(api.body, {'dueAt': null});
      await repository.patchCard(1, 2, const TodoCardPatch(completed: true));
      expect(api.body, {'isCompleted': true});
      final due = DateTime(2026, 3, 1, 12);
      await repository.patchCard(1, 2, TodoCardPatch(dueAt: () => due));
      expect(api.body, {'dueAt': due.toUtc().toIso8601String()});
    });

    test('ordering uses the fields the server expects', () async {
      await repository.reorderColumns(1, [3, 2]);
      expect(api.last, 'PUT /api/v1/todos/boards/1/columns/reorder');
      expect(api.body, {
        'ordered_column_ids': [3, 2],
      });
      await repository.reorderCards(1, 3, [5, 4]);
      expect(api.last, 'PUT /api/v1/todos/boards/1/columns/3/cards/reorder');
      expect(api.body, {
        'orderedCardIds': [5, 4],
      });
    });

    test('members are sent only for shared boards', () async {
      await repository.createBoard(
        const TodoBoardDraft(title: 'А', memberIds: [2]),
      );
      expect(api.body, {'title': 'А', 'visibility': 'personal'});
      await repository.createBoard(
        const TodoBoardDraft(
          title: 'Б',
          shared: true,
          color: '#fff',
          memberIds: [2],
          addInstantly: false,
        ),
      );
      expect(api.body, {
        'title': 'Б',
        'visibility': 'shared',
        'color': '#fff',
        'memberUserIds': [2],
        'instantAddMembers': false,
      });
    });

    test('a disconnected calendar is not an error', () async {
      api.status = 403;
      expect((await repository.calendarStatus()).connected, isFalse);
      await expectLater(
        repository.calendarEvents(DateTime(2026), DateTime(2027)),
        throwsA(isA<TodoCalendarDisconnected>()),
      );
    });

    test('moved calendar cards are remembered on the device', () async {
      expect(await repository.calendarColumns(), isEmpty);
      await repository.saveCalendarColumns({'a': 12});
      expect(await repository.calendarColumns(), {'a': 12});
    });
  });
}

class _Api implements ApiClient {
  String last = '';
  Map<String, dynamic>? body;
  int status = 200;

  http.Response _reply(String call, Map<String, dynamic>? sent) {
    last = call;
    body = sent;
    return http.Response(
      jsonEncode(_board),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  @override
  Future<http.Response> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
    Duration? timeout,
  }) async => _reply('GET $path', queryParameters);

  @override
  Future<http.Response> post(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
    Set<int> allowErrorStatuses = const {},
  }) async => _reply('POST $path', body);

  @override
  Future<http.Response> put(String path, {Map<String, dynamic>? body}) async =>
      _reply('PUT $path', body);

  @override
  Future<http.Response> patch(
    String path, {
    Map<String, dynamic>? body,
  }) async => _reply('PATCH $path', body);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
