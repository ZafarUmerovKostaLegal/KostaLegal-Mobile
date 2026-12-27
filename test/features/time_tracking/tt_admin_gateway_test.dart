import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_admin_gateway.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_report_prefs_store.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_filters.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'reads supported envelopes and prevents malformed rows reaching panels',
    () async {
      final api = _StubApi({
        'users':
            '{"items":[{"auth_user_id":42,"display_name":"Zoe"},'
            '{"id":7,"email":"amy@example.com","weekly_capacity_hours":30},'
            '{"id":5,"is_archived":true},{"id":"not numeric"}]}',
        'reports/partner-confirmations/pending':
            '[{"id":"abc","project_name":"Draft","date_from":"2024-02-01"},{}]',
      });
      final gateway = TtAdminGateway(api);

      final users = await gateway.listUsers();
      expect(users.map((u) => u.id), [7, 42]);
      expect(users.first.capacity, 30);
      final pending = (await gateway.listPending()).single;
      expect(
        [pending.id, pending.title, pending.dateFrom],
        ['abc', 'Draft', '2024-02-01'],
      );
      expect(api.requests, [
        '/api/v1/time-tracking/users',
        '/api/v1/time-tracking/reports/partner-confirmations/pending',
      ]);
    },
  );

  test('history explains an old server and reads events', () async {
    const path = 'reports/partner-confirmations/id%2F7/history';
    final api = _StubApi({
      path: '[{"id":"1","kind":"confirmed","at":"2026-12-14T09:00:00Z"}]',
    });
    final gateway = TtAdminGateway(api);
    expect((await gateway.listHistory('id/7')).single.id, '1');
    api.status = 404;
    await expectLater(
      gateway.listHistory('id/7'),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          contains('пока не отдаёт историю'),
        ),
      ),
    );
  });

  test('preserves confirmation endpoints, escaping, and preview body', () async {
    final api = _StubApi({})
      ..reply = '{"id":"id/7","status":"fully_confirmed"}';
    final gateway = TtAdminGateway(api);
    expect((await gateway.confirm('id/7')).isFullyConfirmed, isTrue);
    await gateway.submitPreview(
      projectId: 'p1',
      dateFrom: '2024-02-01',
      dateTo: '2024-02-29',
    );
    expect(api.posts.map((post) => post.path), [
      '/api/v1/time-tracking/reports/partner-confirmations/id%2F7/confirm',
      '/api/v1/time-tracking/reports/partner-confirmations/submit-from-preview',
    ]);
    expect(api.posts.first.body, isNull);
    expect(api.posts.last.body, {
      'projectId': 'p1',
      'dateFrom': '2024-02-01',
      'dateTo': '2024-02-29',
    });
  });

  test('parses reports, filter users, confirmations and deletes', () async {
    final api = _StubApi({
      'reports/time/projects':
          '{"results":[{"project_id":"p1","project_name":"Alpha","client_name":"Acme",'
          '"total_hours":10,"billable_hours":8,"billable_amount":1600,"currency":"usd",'
          '"users":[{"display_name":"Ivan","total_hours":6,"billable_amount":1200}]}],'
          '"pagination":{"page":1,"per_page":100,"total_pages":2,"total_entries":2,"next_page":2},'
          '"meta":{"totals_all_groups":{"total_hours":10,"billable_hours":8,'
          '"by_currency":[{"currency":"USD","billable_amount":1600}]}}}',
      'reports/users-for-filter':
          '[{"authUserId":9,"displayName":"Boris","email":"b@k.uz"},{"id":2,"email":"a@k.uz"}]',
      'reports/partner-confirmations/pending':
          '{"items":[{"id":"c1","projectName":"Alpha","clientName":"Acme",'
          '"dateFrom":"2026-12-01","dateTo":"2026-12-31","reviewPriority":"red",'
          '"signatures":[{"partnerAuthUserId":1,"confirmedAt":"2026-12-10T08:00:00Z"},{}],'
          '"requiredPartnerAuthUserIds":[1,2],"pendingPartnerAuthUserIds":[2],'
          '"commentsCount":3,"entryCount":5}],"page":1,"pageSize":1,"total":2,'
          '"priorityCounts":{"all":2,"red":1}}',
      'reports/partner-confirmations/confirmed':
          '[{"id":"c2","title":"Beta","invoiceId":"INV-7","dateFrom":"2026-11-01","dateTo":"2026-11-30"}]',
    });
    final gateway = TtAdminGateway(api);

    final page = await gateway.fetchReport(
      const TtReportQuery(
        type: TtReportType.time,
        groupBy: TtReportGroupBy.projects,
        dateFrom: '2026-12-01',
        dateTo: '2026-12-31',
        userIds: [2, 9],
        includeFixedFee: false,
        partnerConfirmedOnly: true,
        projectIds: ['p1', 'p2'],
        clientId: 'k1',
      ),
    );
    expect(page.hasMore, isTrue);
    expect(page.rows.single.title, 'Alpha');
    expect(page.rows.single.subtitle, 'Acme');
    expect(page.rows.single.currency, 'USD');
    expect(page.rows.single.users.single.name, 'Ivan');
    expect(page.totals?.billableHours, 8);
    expect(page.totals?.byCurrency.single.billableAmount, 1600);
    expect(api.queries['/api/v1/time-tracking/reports/time/projects'], {
      'dateFrom': '2026-12-01',
      'dateTo': '2026-12-31',
      'from': '2026-12-01',
      'to': '2026-12-31',
      'page': '1',
      'per_page': '100',
      'user_id': '2,9',
      'include_fixed_fee': 'false',
      'partnerConfirmedOnly': 'true',
      'project_id': 'p1,p2',
      'client_id': 'k1',
    });

    final filterUsers = await gateway.listFilterUsers();
    expect(filterUsers.map((u) => u.displayName), ['a@k.uz', 'Boris']);

    final pending = await gateway.listPendingConfirmations(
      allScope: true,
      priority: TtReviewPriority.red,
    );
    final item = pending.items.single;
    expect(item.priority, TtReviewPriority.red);
    expect(item.signatureOf(1)?.confirmedAt, '2026-12-10T08:00:00Z');
    expect(item.partnerIds, [1, 2]);
    expect(item.pendingPartnerIds, [2]);
    expect(item.commentsCount, 3);
    expect(item.entryCount, 5);
    expect(pending.hasMore, isTrue);
    expect(pending.counts?.of(TtReviewPriority.red), 1);
    expect(
      api.queries['/api/v1/time-tracking/reports/partner-confirmations/pending'],
      {'scope': 'all', 'priority': 'red', 'page': '1', 'pageSize': '50'},
    );

    final confirmed = await gateway.listConfirmedConfirmations();
    expect(confirmed.single.invoiceId, 'INV-7');

    await gateway.deleteConfirmation('c/1');
    expect(api.deletes, [
      '/api/v1/time-tracking/reports/partner-confirmations/c%2F1',
    ]);
  });

  test('parses entries of a report and falls back to shares', () async {
    final api = _StubApi({
      'reports/time/projects': jsonEncode({
        'results': [
          {
            'project_id': 'p1',
            'project_name': 'Alpha',
            'client_name': 'Acme',
            'currency': 'usd',
            'users': [
              {
                'user_id': 2,
                'display_name': 'Ivan',
                'total_hours': 4,
                'billable_hours': 4,
                'billable_amount': 800,
                'entries': [
                  {
                    'time_entry_id': 'e1',
                    'work_date': '2026-12-16T00:00:00',
                    'hours': 1,
                    'is_billable': true,
                    'amount_to_pay': 250,
                    'task_name': 'Call',
                    'notes': 'Call\nWith client',
                    'scope_color': '#fff2cc',
                  },
                  {
                    'id': 'e2',
                    'work_date': '2026-12-17',
                    'hours': 2,
                    'voided_at': '2026-12-18',
                    'void_kind': 'reallocated',
                  },
                ],
              },
            ],
          },
        ],
        'pagination': {'page': 1, 'total_pages': 1, 'total_entries': 1},
      }),
    });
    final page = await TtAdminGateway(api).fetchReport(
      const TtReportQuery(
        type: TtReportType.time,
        groupBy: TtReportGroupBy.projects,
        dateFrom: '2026-12-01',
        dateTo: '2026-12-31',
      ),
    );
    final [first, second] = page.rows.single.users.single.entries;
    expect(first.id, 'e1');
    expect(first.workDate, '2026-12-16');
    expect(first.amount, 250);
    expect(first.note, 'With client');
    expect(first.scopeColor, '#FFF2CC');
    expect(first.projectName, 'Alpha');
    expect(first.currency, 'USD');
    expect(second.amount, 400);
    expect(second.isVoided, isTrue);
    expect(second.isReallocated, isTrue);
  });

  test('sends review, comment, scope and entry changes', () async {
    final api = _StubApi({
      'projects/p1/scope-definitions':
          '[{"color":"#fff2cc","description":"Court"}]',
      'reports/partner-confirmations/c1/comments':
          '[{"id":1,"authUserId":2,"text":"Ok"},{"id":2,"text":""}]',
    })..reply = '{"id":3,"authUserId":2,"text":"Done"}';
    final gateway = TtAdminGateway(api);

    expect((await gateway.listComments('c1')).single.text, 'Ok');
    expect((await gateway.addComment('c1', 'Done')).id, '3');
    expect((await gateway.editComment('c1', '3', 'Done')).authorId, 2);
    await gateway.setPriority('c1', TtReviewPriority.green);
    await gateway.setEntryColor(authUserId: 2, entryId: 'e1');
    expect(await gateway.listScopeNames('p1'), {'#FFF2CC': 'Court'});
    await gateway.saveScopeName('p1', '#FFF2CC', 'Meeting');
    await gateway.revokeSignature('c1', 7);
    await gateway.releaseEntry(authUserId: 2, entryId: 'e1');

    const reports = '/api/v1/time-tracking/reports/partner-confirmations';
    expect(api.changes, [
      [
        '$reports/c1/comments/3',
        {'text': 'Done'},
      ],
      [
        '$reports/c1',
        {'reviewPriority': 'green'},
      ],
      [
        '/api/v1/time-tracking/users/2/time-entries/e1',
        {'scopeColor': null},
      ],
      [
        '/api/v1/time-tracking/projects/p1/scope-definitions',
        {'color': '#FFF2CC', 'description': 'Meeting'},
      ],
    ]);
    expect(api.deletes, [
      '$reports/c1/signatures/7',
      '/api/v1/time-tracking/users/2/time-entries/e1',
    ]);
    expect(api.deleteBodies.last, {'voidKind': 'reallocated'});
  });

  test('exports a file and rejects an error page', () async {
    final api = _StubApi({});
    final gateway = TtAdminGateway(api);
    const query = TtReportQuery(
      type: TtReportType.time,
      groupBy: TtReportGroupBy.projects,
      dateFrom: '2026-12-01',
      dateTo: '2026-12-31',
    );
    final file = await gateway.exportReport(query, TtExportFormat.csv);
    expect(file.name, endsWith('2026-12-01_2026-12-31.csv'));
    expect(file.bytes, [1, 2]);
    final uri = Uri.parse(api.requests.single);
    expect(uri.path, '/api/v1/time-tracking/reports/time/projects/export');
    expect(uri.queryParameters['export'], 'detail');
    expect(uri.queryParameters.containsKey('page'), isFalse);

    api.binaryType = 'application/json';
    await expectLater(
      gateway.exportReport(query, TtExportFormat.xlsx),
      throwsA(isA<ServerException>()),
    );
  });

  test('remembers report filters and survives broken data', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = TtReportPrefsStore(prefs);
    final today = DateTime(2026, 12, 18);
    expect(store.read(today), isNull);
    final filters = TtReportFilters(anchor: today, userIds: const [2]);
    await store.write(filters);
    expect(store.read(today), filters);
    await prefs.setString('tt_report_filters_v1', '{oops');
    expect(store.read(today), isNull);
  });
}

class _StubApi implements ApiClient {
  _StubApi(this.responses);

  final Map<String, String> responses;
  final requests = <String>[];
  final queries = <String, Map<String, String>?>{};
  final posts = <({String path, Map<String, dynamic>? body})>[];
  final deletes = <String>[];
  final deleteBodies = <Map<String, dynamic>?>[];
  final changes = <List<Object?>>[];
  String reply = '{}';
  int status = 200;
  String binaryType = 'text/csv';

  @override
  Future<http.Response> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
    Duration? timeout,
  }) async {
    requests.add(path);
    queries[path] = queryParameters;
    const root = '/api/v1/time-tracking/';
    expect(path, startsWith(root));
    return http.Response(
      responses[path.substring(root.length)]!,
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  @override
  Future<http.Response> post(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
    Set<int> allowErrorStatuses = const {},
  }) async {
    expect(requiresAuth, isTrue);
    posts.add((path: path, body: body));
    return http.Response(reply, 200);
  }

  @override
  Future<http.Response> delete(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    deletes.add(path);
    deleteBodies.add(body);
    return http.Response('{}', 200);
  }

  @override
  Future<http.Response> patch(String path, {Map<String, dynamic>? body}) async {
    changes.add([path, body]);
    return http.Response(reply, 200);
  }

  @override
  Future<http.Response> put(String path, {Map<String, dynamic>? body}) async {
    changes.add([path, body]);
    return http.Response(reply, 200);
  }

  @override
  Future<http.Response> getBinary(
    String path, {
    Duration timeout = const Duration(minutes: 2),
  }) async {
    requests.add(path);
    return http.Response.bytes(
      [1, 2],
      200,
      headers: {'content-type': binaryType},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
