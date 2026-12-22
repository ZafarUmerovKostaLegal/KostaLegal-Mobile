import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/admin/data/admin_parsers.dart';
import 'package:kosta_legal/features/admin/data/admin_repository_impl.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';

import 'admin_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

void main() {
  late List<http.Request> requests;
  late (int, Object?) Function(http.Request request) reply;
  late AdminRepositoryImpl repository;

  setUp(() {
    requests = [];
    reply = (_) => (200, {});
    final client = ApiClient(
      sessionTokens: _Tokens(),
      gatewayBase: () => 'https://api.test',
      httpClient: MockClient((request) async {
        requests.add(request);
        final (status, body) = reply(request);
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          status,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.close);
    repository = AdminRepositoryImpl(
      apiClient: client,
      now: () => DateTime.utc(2026, 12, 17),
    );
  });

  String path() => requests.last.url.path;
  Object? sent() => jsonDecode(requests.last.body);

  test('разбирает сотрудников обоих форматов', () {
    final user = parseAdminUser({
      'id': '12',
      'displayName': 'Анна',
      'is_blocked': 1,
      'isArchived': 'true',
      'time_tracking_role': 'Менеджер',
      'initials': 'abc',
      'weekly_capacity_hours': '37.50',
    })!;
    expect((user.id, user.name, user.initials), (12, 'Анна', 'ABC'));
    expect((user.blocked, user.archived), (true, true));
    expect(user.ttRole, TimeTrackingRole.manager);
    expect(user.weeklyCapacity, 37.5);
    expect(parseAdminUser({'id': 0}), isNull);
    expect(parseAdminUser('x'), isNull);

    final manual = parseTimeTrackingUser({
      'id': manualUserIdFloor + 1,
      'role': 'user',
      'can_transfer_time_without_project_access': true,
    })!;
    expect(manual.manual, isTrue);
    expect(manual.role, isEmpty);
    expect(manual.ttRole, TimeTrackingRole.user);
    expect(manual.canTransferWithoutAccess, isTrue);
  });

  test('список: параметры запроса и сводка', () async {
    reply = (_) => (
      200,
      {
        'items': [
          {'id': 1, 'email': 'a@b.c', 'role': 'Партнер'},
          {'id': null},
        ],
        'total': 40,
        'summary': {
          'total': 50,
          'active': 45,
          'blocked': 2,
          'archived': 3,
          'roles': [
            {'name': 'Партнер', 'count': 4},
            {'name': '', 'count': 4},
          ],
        },
      },
    );
    final page = await repository.users(
      const AdminUsersFilter(query: ' ан ', role: 'Партнер'),
      skip: 24,
      limit: 24,
    );
    expect(requests.single.url.queryParameters, {
      'include_archived': 'false',
      'skip': '24',
      'limit': '24',
      'q': 'ан',
      'role': 'Партнер',
    });
    expect(page.items.single.title, 'a@b.c');
    expect((page.total, page.summary.active), (40, 45));
    expect(page.summary.roles, {'Партнер': 4});
  });

  test('изменения сотрудника уходят по нужным адресам', () async {
    await repository.setRole(5, 'Партнер');
    expect((requests.last.method, path()), ('PATCH', '/api/v1/users/5/role'));
    expect(sent(), {'role': 'Партнер'});
    await repository.setTimeTrackingRole(5, TimeTrackingRole.none);
    expect(path(), '/api/v1/users/5/time-tracking-role');
    expect(sent(), {'time_tracking_role': null});
    await repository.setPosition(5, null);
    expect(sent(), {'position': null});
    await repository.setBlocked(5, true);
    expect(path(), '/api/v1/users/5/block');
    expect(sent(), {'is_blocked': true});
    await repository.setArchived(5, false);
    expect(path(), '/api/v1/users/5/archive');
    expect(sent(), {'is_archived': false});
  });

  test('общая ошибка сервиса получает понятный текст', () async {
    reply = (_) => (503, {'detail': 'Auth service error'});
    await expectLater(
      repository.setRole(5, 'Партнер'),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          contains('отклонил'),
        ),
      ),
    );
  });

  test('карточка ищет сотрудника и в учёте времени', () async {
    reply = (request) => request.url.path == '/api/v1/users/7'
        ? (404, {'detail': 'нет'})
        : (200, {'id': 7, 'display_name': 'Из учёта', 'role': 'manager'});
    final user = await repository.user(7);
    expect(user.name, 'Из учёта');
    expect(user.ttRole, TimeTrackingRole.manager);
    requests.clear();
    reply = (_) => (200, {'id': manualUserIdFloor + 3});
    await repository.user(manualUserIdFloor + 3);
    expect(
      requests.single.url.path,
      '/api/v1/time-tracking/users/${manualUserIdFloor + 3}',
    );
  });

  test('инициалы, нагрузка и архив внештатного', () async {
    reply = (_) => (200, {'id': 2, 'initials': null});
    expect((await repository.setInitials(2, '')).initials, isEmpty);
    expect(sent(), {'initials': null});
    await repository.syncUser(lawyer);
    expect(path(), '/api/v1/time-tracking/users');
    expect(sent(), {
      'auth_user_id': 2,
      'email': 'msokolova@example.test',
      'display_name': 'Мария Соколова',
      'picture': null,
      'role': 'user',
      'is_blocked': false,
      'is_archived': false,
      'weekly_capacity_hours': 40,
    });
    await repository.syncUser(newcomer);
    expect((sent()! as Map).containsKey('weekly_capacity_hours'), isFalse);
    await repository.setManualArchived(manualUser, true);
    expect(sent(), {'isArchived': true, 'isBlocked': false});
  });

  test('ставки: чтение и закрытая себестоимость', () async {
    reply = (request) => request.url.queryParameters['kind'] == 'cost'
        ? (403, {'detail': 'нет прав'})
        : (
            200,
            [
              {
                'id': 'r',
                'amount': '120.50',
                'currency': 'usd',
                'valid_from': '2026-01-01',
                'valid_to': null,
                'applies_to_project_id': 'p',
              },
              {'id': 'broken'},
            ],
          );
    final rate = (await repository.billableRates(2)).single;
    expect((rate.amount, rate.currency, rate.projectId), (120.5, 'USD', 'p'));
    expect((rate.from, rate.to), ('2026-01-01', null));
    expect(await repository.costRates(2), isNull);
  });

  test('ставки: запись', () async {
    const rate = RateDraft(
      kind: RateKind.cost,
      amount: 130.5,
      currency: 'USD',
      from: '2026-05-01',
    );
    await repository.createRate(2, rate);
    expect(path(), '/api/v1/time-tracking/users/2/hourly-rates');
    expect(sent(), {
      'rateKind': 'cost',
      'amount': '130.5',
      'currency': 'USD',
      'validFrom': '2026-05-01',
      'validTo': null,
    });
    await repository.setRateEnd(2, 'r/1', null);
    expect(requests.last.url.toString(), endsWith('/hourly-rates/r%2F1'));
    expect(sent(), {'validTo': null});
    reply = (_) => (
      200,
      {
        'new_rate': {'id': 'n'},
      },
    );
    expect(await repository.changeRateFrom(2, rate, sourceRateId: 'r'), 'n');
    expect(sent(), {
      'rateKind': 'cost',
      'effectiveFrom': '2026-05-01',
      'amount': '130.5',
      'currency': 'USD',
      'sourceRateId': 'r',
    });
    await repository.deleteRate(2, 'r');
    expect(requests.last.method, 'DELETE');
  });

  test('проекты, партнёры и доступ', () async {
    reply = (request) => switch (request.url.path) {
      '/api/v1/time-tracking/clients' => (
        200,
        [
          {'id': 'c', 'name': 'Клиент'},
        ],
      ),
      '/api/v1/time-tracking/projects' => (
        200,
        {
          'items': [
            {'id': 'old', 'client_id': 'c', 'end_date': '2026-12-01'},
            {
              'id': 'p',
              'client_id': 'c',
              'name': 'Проект',
              'partnerAuthUserIds': [3],
              'participant_auth_user_ids': ['4'],
            },
          ],
        },
      ),
      '/api/v1/users/partners' => (
        200,
        {
          'items': [
            {'id': 3, 'display_name': 'Пётр'},
          ],
        },
      ),
      _ => (
        200,
        {
          'projectIds': ['p', 'p', ''],
        },
      ),
    };
    final projects = await repository.projects();
    expect(projects.map((p) => (p.id, p.active)), [
      ('p', true),
      ('old', false),
    ]);
    expect(projects.first.label, 'Клиент · Проект');
    expect(projects.first.teamIds, {3, 4});
    expect((await repository.partners()).single.name, 'Пётр');
    expect(await repository.projectAccess(2), ['p']);
    await repository.setProjectAccess(2, ['p', 'x']);
    expect(requests.last.method, 'PUT');
    expect(sent(), {
      'projectIds': ['p', 'x'],
    });
    await repository.setTransferWithoutAccess(2, true);
    expect(path(), endsWith('/users/2/transfer-without-project-access'));
    expect(sent(), {'enabled': true});
  });

  test('отказ по правилу партнёра переводится', () async {
    reply = (_) =>
        (400, {'detail': 'По проекту «Икс» среди пользователей нет партнёра'});
    await expectLater(
      repository.setProjectAccess(2, const []),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          contains('«Икс» должен остаться'),
        ),
      ),
    );
  });

  test('часы складываются по всем страницам', () async {
    reply = (request) {
      final page = request.url.queryParameters['page'];
      return (
        200,
        {
          'results': [
            {'project_id': 'p', 'total_hours': page == '1' ? 2 : '1.5'},
            {'project_id': 'q', 'total_hours': 0},
          ],
          'pagination': {'next_page': page == '1' ? 2 : null, 'total_pages': 2},
        },
      );
    };
    expect(await repository.projectHours(2, '2026-12-01', '2026-12-31'), {
      'p': 3.5,
    });
    expect(requests, hasLength(2));
    expect(requests.first.url.queryParameters['user_id'], '2');
    expect(requests.first.url.queryParameters['dateTo'], '2026-12-31');
  });

  test('записи фильтруются по проекту и сортируются', () async {
    Map<String, Object?> entry(String id, String day, [String p = 'p']) => {
      'id': id,
      'work_date': day,
      'duration_seconds': 60,
      'project_id': p,
    };
    reply = (_) => (
      200,
      [
        entry('1', '2026-12-01'),
        entry('2', '2026-12-05'),
        entry('3', '2026-12-06', 'other'),
        {...entry('4', '2026-12-07'), 'is_voided': true},
      ],
    );
    final entries = await repository.projectEntries(2, 'p', 'a', 'b');
    expect(entries.map((e) => e.id), ['2', '1']);
  });

  test('адрес фото приводится к шлюзу', () async {
    expect(photoRequestPath('/api/v1/media/a/1.jpg'), '/api/v1/media/a/1.jpg');
    expect(photoRequestPath('a/1.jpg'), '/api/v1/media/a/1.jpg');
    expect(
      photoRequestPath('https://x.test/api/v1/attendance/f?id=1'),
      '/api/v1/attendance/f?id=1',
    );
    expect(() => photoRequestPath(' '), throwsFormatException);
    await repository.photo('https://evil.test/api/v1/media/a.jpg');
    expect(requests.single.url.host, 'api.test');
  });
}
