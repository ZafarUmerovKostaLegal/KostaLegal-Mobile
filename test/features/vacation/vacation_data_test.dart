import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/vacation/data/vacation_parsers.dart';
import 'package:kosta_legal/features/vacation/data/vacation_repository_impl.dart';
import 'package:kosta_legal/features/vacation/data/vacation_schedule_repository_impl.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_schedule_models.dart';
import 'package:kosta_legal/features/vacation/domain/repositories/vacation_repository.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json'},
);

const _request = {
  'id': 5,
  'status': 'pending',
  'kindCode': 1,
  'kind': 'annual_vacation',
  'employeeUserId': 10,
  'employeeFullName': 'Анна Иванова',
  'employeeEmail': 'a@example.com',
  'employeePosition': 'Юрист',
  'partnerUserId': 20,
  'partnerFullName': 'Партнёр',
  'partnerEmail': 'p@example.com',
  'dateFrom': '2026-09-11',
  'dateTo': '2026-09-15',
  'daysCount': 5,
  'managingPartnerFullName': 'Управляющий',
  'filedByUserId': 30,
  'filedByName': 'Офис',
  'createdAt': '2026-09-01T00:00:00Z',
};

void main() {
  final requests = <http.Request>[];
  late http.Response Function(http.Request request) answer;
  late VacationRepositoryImpl vacations;
  late VacationScheduleRepositoryImpl schedule;

  setUp(() {
    requests.clear();
    final api = ApiClient(
      sessionTokens: _Tokens(),
      gatewayBase: () => 'https://gw.test',
      httpClient: MockClient((request) async {
        requests.add(request);
        return answer(request);
      }),
    );
    vacations = VacationRepositoryImpl(apiClient: api);
    schedule = VacationScheduleRepositoryImpl(apiClient: api);
  });

  String last() =>
      '${requests.last.method} ${requests.last.url.path}'
      '${requests.last.url.hasQuery ? '?${requests.last.url.query}' : ''}';

  group('ответы сервера', () {
    test('заявка в camelCase читается целиком', () {
      final parsed = parseLeaveRequests([_request]).single;
      expect(parsed.employeeName, 'Анна Иванова');
      expect(parsed.employeePosition, 'Юрист');
      expect(parsed.partnerUserId, 20);
      expect(parsed.partnerName, 'Партнёр');
      expect(parsed.dateFrom, '2026-09-11');
      expect(parsed.daysCount, 5);
      expect(parsed.managingPartnerName, 'Управляющий');
      expect(parsed.filedByUserId, 30);
      expect(parsed.createdAt, isNotNull);
    });

    test('заявка в snake_case читается так же', () {
      String snake(String key) => key.replaceAllMapped(
        RegExp('[A-Z]'),
        (match) => '_${match[0]!.toLowerCase()}',
      );
      expect(
        parseLeaveRequest({
          for (final MapEntry(:key, :value) in _request.entries)
            snake(key): value,
        }),
        parseLeaveRequest(_request),
      );
    });

    test('остаток в camelCase', () {
      final balance = parseLeaveBalance(const {
        'year': 2026,
        'entitledDays': 21,
        'usedDays': 4,
        'pendingDays': 2,
        'remainingDays': 15,
        'continuous14Satisfied': true,
        'minContinuousDays': 14,
        'flexibleDaysMax': 7,
        'flexibleDaysUsed': 6,
        'flexibleDaysRemaining': 1,
      });
      expect(balance.entitledDays, 21);
      expect(balance.remainingDays, 15);
      expect(balance.continuousSatisfied, isTrue);
      expect(balance.flexibleDaysRemaining, 1);
    });

    test('партнёры в camelCase', () {
      expect(
        parsePartners(const [
          {'userId': 1, 'displayName': 'Олег', 'email': 'o@example.com'},
        ]).single.name,
        'Олег',
      );
    });

    test('карточка сотрудника и ручные записи', () {
      final card = parsePersonSchedule(const {
        'id': 2,
        'full_name': 'Анна',
        'auth_user_id': 11,
        'absence_days': [
          {
            'id': 9,
            'absence_on': '2026-05-02',
            'kind': 'sick_leave',
            'kind_code': 2,
          },
          {
            'id': 8,
            'absence_on': '2026-05-01',
            'kind': 'sick_leave',
            'kind_code': 2,
          },
          {'id': 7},
        ],
        'leave_documents': [
          {
            'leave_request_id': 5,
            'date_from': '2026-05-01',
            'date_to': '2026-05-02',
            'kind': 'sick_leave',
            'signed': true,
            'signed_by_name': 'Офис',
          },
        ],
      })!;
      expect(card.days.map((day) => day.id), [8, 9]);
      expect(card.documents.single.signed, isTrue);
      expect(card.documents.single.signedBy, 'Офис');

      final entry = parseManualEntries(const [
        {
          'id': 3,
          'kindCode': 2,
          'kind': 'sick_leave',
          'labelRu': 'Больничный',
          'dateFrom': '2026-05-01',
          'dateTo': '2026-05-02',
          'createdByName': 'Офис',
          'documents': [
            {'id': 4, 'originalFilename': 'a.pdf'},
            {'id': 5},
          ],
        },
      ]).single;
      expect(entry.title, 'Больничный');
      expect(entry.from, '2026-05-01');
      expect(entry.files.map((file) => file.name), ['a.pdf', 'Документ 5']);
    });
  });

  test('список заявок по области', () async {
    answer = (_) => _json([_request]);
    expect(await vacations.fetchRequests(LeaveScope.all), hasLength(1));
    expect(last(), 'GET /api/v1/vacations/leave-requests?scope=all&status=any');
  });

  test('заявка за сотрудника', () async {
    answer = (_) => _json(_request, 201);
    final created = await vacations.create(
      const LeaveRequestDraft(
        kind: 'annual_vacation',
        dateFrom: '2026-09-11',
        dateTo: '2026-09-15',
        partnerUserId: 20,
        employeeUserId: 10,
        employeeName: 'Анна Иванова',
      ),
    );
    expect(created.id, 5);
    expect(jsonDecode(requests.last.body), {
      'kind': 'annual_vacation',
      'date_from': '2026-09-11',
      'date_to': '2026-09-15',
      'partner_user_id': 20,
      'employee_user_id': 10,
      'employee_full_name': 'Анна Иванова',
    });
  });

  test('своя заявка не содержит полей сотрудника', () async {
    answer = (_) => _json(_request, 201);
    await vacations.create(
      const LeaveRequestDraft(
        kind: 'sick_leave',
        dateFrom: '2026-09-11',
        dateTo: '2026-09-15',
        partnerUserId: 20,
      ),
    );
    expect(requests.last.body, isNot(contains('employee')));
  });

  test('остаток сотрудника, удаление и PDF', () async {
    answer = (_) => _json({'year': 2026});
    await vacations.fetchBalance(2026, employeeUserId: 11);
    expect(
      last(),
      'GET /api/v1/vacations/leave-balance?year=2026&employeeUserId=11',
    );
    answer = (_) => http.Response('', 204);
    await vacations.delete(5);
    expect(last(), 'DELETE /api/v1/vacations/leave-requests/5');
    answer = (_) => http.Response.bytes([1, 2], 200);
    expect(await vacations.application(5), [1, 2]);
    expect(last(), 'GET /api/v1/vacations/leave-requests/5/pdf');
  });

  test('команды без архивных, участники вместе с партнёром', () async {
    answer = (_) => _json([
      {
        'id': 'a',
        'name': 'Litigation',
        'partner_auth_user_id': 1,
        'member_auth_user_ids': [2, 3],
      },
      {'id': 'b', 'name': 'Old', 'isArchived': true},
    ]);
    final team = (await schedule.teams()).single;
    expect(team.memberIds, {1, 2, 3});
    expect(last(), 'GET /api/v1/time-tracking/teams');
    await schedule.myTeams();
    expect(last(), 'GET /api/v1/time-tracking/teams/mine');
  });

  test('синхронизация и скрытие', () async {
    answer = (_) => _json({
      'authUserIds': [11],
      'employeeIds': [3],
    });
    await schedule.sync(2026);
    expect(last(), 'POST /api/v1/vacations/schedule/employees/sync?year=2026');
    final roster = await schedule.setHidden(
      const SchedulePerson(id: 2, name: 'A', authUserId: 11),
      hidden: true,
    );
    expect(last(), 'PATCH /api/v1/vacations/schedule/roster-hidden');
    expect(jsonDecode(requests.last.body), {'authUserId': 11, 'hidden': true});
    expect(roster.userIds, {11});
    expect(roster.personIds, {3});
    await schedule.setHidden(
      const SchedulePerson(id: 3, name: 'B'),
      hidden: false,
    );
    expect(jsonDecode(requests.last.body), {'employeeId': 3, 'hidden': false});
  });

  group('за кого можно подать', () {
    final users = [
      {'id': 30, 'display_name': 'Я'},
      {'id': 11, 'display_name': 'Борис', 'position': 'Юрист'},
      {'id': 12, 'display_name': 'Архив', 'is_archived': true},
      {'id': 13, 'display_name': 'Завхоз', 'is_manual': true},
    ];
    final people = [
      {'id': 1, 'full_name': 'Анна', 'auth_user_id': 2000000001},
      {'id': 2, 'full_name': 'Борис', 'auth_user_id': 11},
    ];

    http.Response reply(http.Request request) =>
        _json(request.url.path.endsWith('/users') ? users : people);

    test('все сотрудники, кроме себя и архива', () async {
      answer = reply;
      final staff = await schedule.staff(2026, withAccounts: true, selfId: 30);
      expect(staff.map((option) => option.name), ['Анна', 'Борис', 'Завхоз']);
    });

    test('только без учётной записи', () async {
      answer = reply;
      final staff = await schedule.staff(2026, withAccounts: false, selfId: 30);
      expect(staff.map((option) => option.name), ['Анна', 'Завхоз']);
    });

    test('ошибка видна, только если предложить некого', () async {
      answer = (request) => request.url.path.endsWith('/users')
          ? _json({'detail': 'нет прав'}, 403)
          : _json(people);
      final staff = await schedule.staff(2026, withAccounts: true, selfId: 30);
      expect(staff.single.name, 'Анна');
      answer = (_) => _json({'detail': 'нет прав'}, 403);
      expect(
        schedule.staff(2026, withAccounts: true, selfId: 30),
        throwsA(isA<ServerException>()),
      );
    });
  });

  test('связь с пользователем: без служебных и заблокированных', () async {
    answer = (_) => _json([
      {'id': 1, 'displayName': 'Борис', 'email': 'b@example.com'},
      {'id': 2, 'displayName': 'Инфо', 'email': 'info@example.com'},
      {'id': 3, 'displayName': 'Блок', 'isBlocked': true},
      {'id': 4, 'displayName': 'Главный администратор'},
    ]);
    final option = (await schedule.linkOptions()).single;
    expect(option.name, 'Борис');
    answer = (_) => _json({'id': 2});
    await schedule.link(2, option);
    expect(last(), 'PATCH /api/v1/vacations/schedule/employees/2');
    expect(jsonDecode(requests.last.body), {
      'auth_user_id': 1,
      'email': 'b@example.com',
    });
    await schedule.link(2, null);
    expect(jsonDecode(requests.last.body), {
      'auth_user_id': null,
      'email': null,
    });
  });

  test('карточка: адреса запросов', () async {
    answer = (_) => _json({'id': 2, 'full_name': 'Анна'});
    await schedule.person(2, 2026);
    expect(last(), 'GET /api/v1/vacations/schedule/employees/2?year=2026');
    answer = (_) => _json([]);
    await schedule.entries(2, 2026);
    expect(
      last(),
      'GET /api/v1/vacations/schedule/manual-entries?year=2026&employeeId=2',
    );
    answer = (_) => http.Response('', 204);
    await schedule.removeDay(9);
    expect(last(), 'DELETE /api/v1/vacations/schedule/absence-days/9');
    await schedule.removePerson(2);
    expect(last(), 'DELETE /api/v1/vacations/schedule/employees/2');
    await schedule.removeEntryFile(3, 4);
    expect(
      last(),
      'DELETE /api/v1/vacations/schedule/manual-entries/3/documents/4',
    );
    await schedule.removeEntry(3);
    expect(last(), 'DELETE /api/v1/vacations/schedule/manual-entries/3');
    answer = (_) => http.Response.bytes([1], 200);
    await schedule.entryFile(3, 4);
    expect(
      last(),
      'GET /api/v1/vacations/schedule/manual-entries/3/documents/4/download',
    );
    await schedule.application(2, 5);
    expect(
      last(),
      'GET /api/v1/vacations/schedule/employees/2/leave-requests/5/pdf',
    );
  });

  test('подписанное заявление уходит файлом', () async {
    final folder = await Directory.systemTemp.createTemp('vacation');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/a.pdf')..writeAsStringSync('%PDF');
    answer = (_) => _json({
      'leave_request_id': 5,
      'date_from': '2026-05-01',
      'date_to': '2026-05-02',
      'kind': 'annual_vacation',
      'signed': true,
    });
    final saved = await schedule.uploadSigned(
      2,
      5,
      path: file.path,
      name: 'a.pdf',
    );
    expect(saved!.signed, isTrue);
    expect(
      last(),
      'POST /api/v1/vacations/schedule/employees/2/leave-requests/5/signed-pdf',
    );
    expect(requests.last.body, contains('name="file"'));
    expect(requests.last.body, contains('filename="a.pdf"'));
  });
}
