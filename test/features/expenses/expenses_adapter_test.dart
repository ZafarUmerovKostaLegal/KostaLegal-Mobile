import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/expenses/data/datasources/expenses_remote_data_source.dart';
import 'package:kosta_legal/features/expenses/data/repositories/expenses_repository_impl.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_form.dart';

import 'expenses_test_support.dart';

ExpensesRepositoryImpl repository(MockClient client) => ExpensesRepositoryImpl(
  remote: ExpensesRemoteDataSourceImpl(
    apiClient: ApiClient(
      sessionTokens: _FakeTokens(),
      gatewayBase: () => 'https://example.test',
      httpClient: client,
    ),
  ),
);

void main() {
  test('authors skip service and disabled accounts', () async {
    final repo = repository(
      MockClient((request) async {
        expect(request.url.path, '/api/v1/users/colleagues');
        return http.Response(
          jsonEncode([
            {'id': 1, 'display_name': 'Anna', 'email': 'anna@example.test'},
            {'id': 2, 'display_name': 'Info', 'email': 'info@example.test'},
            {'id': 3, 'display_name': 'Old', 'is_archived': true},
          ]),
          200,
        );
      }),
    );
    final people = (await repo.authors()).getOrElse(() => fail('no authors'));
    expect(people.map((person) => person.id), [1]);
  });

  test(
    'list adapter keeps query contract and supports legacy response aliases',
    () async {
      final repo = repository(
        MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/v1/expenses');
          expect(request.url.queryParameters, {
            'limit': '10',
            'skip': '2',
            'status': 'draft',
            'dateFrom': '2026-01-01',
            'q': 'taxi',
            'projectId': 'project',
          });
          return http.Response(
            '{"results":[null,{},{"uuid":"e1","amount_uzs":{"\$numberDecimal":"12 345,50"},'
            '"status":"DRAFT","expense_date":"2026-01-02","created_by":{"id":"7","full_name":"Author"},'
            '"project":{"name":"Project"},"is_reimbursable":true}]}',
            200,
          );
        }),
      );

      final result = await repo.list(
        query: const ExpensesListQuery(
          limit: 10,
          skip: 2,
          status: 'draft',
          dateFrom: '2026-01-01',
          q: ' taxi ',
          projectId: ' project ',
        ),
      );
      final entry = result
          .getOrElse(() => fail('Expected a decoded list'))
          .single;
      expect(entry.id, 'e1');
      expect(entry.status, ExpenseStatus.draft);
      expect(entry.formattedAmount, '12 345,50 UZS');
      expect(entry.authorName, 'Author');
      expect(entry.createdByUserId, 7);
      expect(entry.projectName, 'Project');
      expect(entry.isReimbursable, isTrue);
      expect(entry.date, DateTime(2026, 1, 2));
    },
  );

  test(
    'write adapter serializes calendar date and reason and encodes the id',
    () async {
      final requests = <http.Request>[];
      final repo = repository(
        MockClient((request) async {
          requests.add(request);
          return http.Response('{"expense":{"id":"e/a","amountUzs":25}}', 200);
        }),
      );

      final created = await repo.create(taxi);
      final rejected = await repo.submitAction(
        id: 'e/a',
        action: ExpenseAction.reject,
        reason: ' missing receipt ',
      );
      expect(created.getOrElse(() => fail('Expected creation')).id, 'e/a');
      expect(rejected.isRight(), isTrue);
      expect(requests.map((request) => request.method), ['POST', 'POST']);
      expect(requests.last.url.pathSegments, [
        'api',
        'v1',
        'expenses',
        'e/a',
        'reject',
      ]);
      expect(jsonDecode(requests.first.body), {
        'description': 'taxi',
        'expenseDate': '2026-01-02',
        'amountUzs': 25,
        'exchangeRate': 12000,
        'expenseType': 'other',
        'isReimbursable': false,
        'paymentMethod': 'transfer',
      });
      expect(jsonDecode(requests.last.body), {'reason': 'missing receipt'});
    },
  );

  test('update, delete and commented actions use their endpoints', () async {
    final requests = <http.Request>[];
    final repo = repository(
      MockClient((request) async {
        requests.add(request);
        return request.method == 'DELETE'
            ? http.Response('', 204)
            : http.Response('{"id":"e/a","amountUzs":25}', 200);
      }),
    );
    final updated = await repo.update(
      'e/a',
      ExpenseInput(
        amount: 30,
        description: ' taxi ',
        date: DateTime(2026, 1, 2),
        expenseType: 'client_expense',
        isReimbursable: true,
        paymentMethod: 'cash',
        exchangeRate: 12000,
        reimbursementCardNumber: '8600 0000 0000 0001',
        projectId: 'p1',
        comment: ' note ',
      ),
    );
    final deleted = await repo.delete('e/a');
    for (final action in [
      ExpenseAction.revise,
      ExpenseAction.unpay,
      ExpenseAction.unapprove,
    ]) {
      await repo.submitAction(id: 'e/a', action: action, reason: ' why ');
    }

    expect(updated.isRight(), isTrue);
    expect(deleted.isRight(), isTrue);
    expect(requests.map((r) => '${r.method} ${r.url.pathSegments.last}'), [
      'PUT e/a',
      'DELETE e/a',
      'POST revise',
      'POST unpay',
      'POST unapprove',
    ]);
    expect(jsonDecode(requests.first.body), {
      'description': 'taxi',
      'expenseDate': '2026-01-02',
      'amountUzs': 30,
      'exchangeRate': 12000,
      'expenseType': 'client_expense',
      'isReimbursable': true,
      'paymentMethod': 'cash',
      'reimbursementCardNumber': '8600000000000001',
      'partnerUserId': null,
      'projectId': 'p1',
      'expenseCategoryId': '',
      'vendor': '',
      'comment': 'note',
    });
    for (final request in requests.skip(2)) {
      expect(jsonDecode(request.body), {'comment': 'why'});
    }
  });

  test('files are uploaded, fetched and removed by their own routes', () async {
    final requests = <http.BaseRequest>[];
    final repo = repository(
      MockClient((request) async {
        requests.add(request);
        return request.url.path.endsWith('/file')
            ? http.Response.bytes([1, 2, 3], 200)
            : http.Response(
                '{"id":"e1","status":"approved",'
                '"reimbursementCardNumber":"8600000000000001",'
                '"approvedBy":{"id":4,"displayName":"Boss"},'
                '"approvedAt":"2026-01-03T10:00:00",'
                '"attachments":[{"id":"a1","fileName":"check.pdf",'
                '"sizeBytes":2048,"attachmentKind":"payment_receipt"},'
                '{"id":"a2","fileName":"old.pdf"}],'
                '"statusHistory":[{"toStatus":"approved","changedByUserId":4,'
                '"comment":"ok","changedAt":"2026-01-03T10:00:00"}]}',
                200,
              );
      }),
    );
    final bytes = await repo.attachmentFile('e1', 'a/1');
    expect(bytes.getOrElse(() => fail('Expected a file')), [1, 2, 3]);
    final removed = (await repo.deleteAttachment(
      'e1',
      'a/1',
    )).getOrElse(() => fail('Expected an expense'));
    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'GET /api/v1/expenses/e1/attachments/a%2F1/file',
      'POST /api/v1/expenses/e1/attachments/a%2F1/delete',
    ]);
    expect(removed.attachments, const [
      ExpenseAttachment(
        id: 'a1',
        name: 'check.pdf',
        size: 2048,
        kind: ExpenseFileKind.receipt,
      ),
      ExpenseAttachment(id: 'a2', name: 'old.pdf'),
    ]);
    expect(removed.history.single.status, ExpenseStatus.approved);
    expect(removed.history.single.comment, 'ok');
    expect(removed.approvedBy?.name, 'Boss');
    expect(removed.approvedAt, DateTime(2026, 1, 3, 10));
    expect(removed.reimbursementCardNumber, '8600000000000001');
  });

  test('form lookups are parsed and sorted', () async {
    final repo = repository(
      MockClient(
        (request) async => http.Response(switch (request.url.path) {
          '/api/v1/users/partners' =>
            '{"items":[{"id":2,"display_name":"Zoe"},'
                '{"id":1,"email":"amy@example.test"},{"id":0}]}',
          '/api/v1/time-tracking/projects-for-expenses' =>
            '[{"id":"p2","name":"B","clientName":"Beta"},'
                '{"id":"p1","name":"A","clientName":"Alpha","code":"A-1"},'
                '{"id":"p3","name":"C","clientName":"Gamma",'
                '"isArchived":true}]',
          _ => '{"lowLimitUzs":500000,"lowTierEnabled":true}',
        }, 200),
      ),
    );
    expect((await repo.partners()).getOrElse(() => const []), const [
      ExpensePerson(id: 1, name: 'amy@example.test', email: 'amy@example.test'),
      ExpensePerson(id: 2, name: 'Zoe'),
    ]);
    expect((await repo.projects()).getOrElse(() => const []).map((p) => p.id), [
      'p1',
      'p2',
    ]);
    expect(
      (await repo.approvalRouting()).getOrElse(() => const ApprovalRouting()),
      const ApprovalRouting(lowLimitUzs: 500000),
    );
  });

  test(
    'malformed transport payload becomes a typed repository failure',
    () async {
      final repo = repository(
        MockClient((_) async => http.Response('<html>', 200)),
      );
      final result = await repo.getById('e1');
      result.fold(
        (error) =>
            expect(error, const ServerFailure('Некорректный ответ расхода')),
        (_) => fail('Expected a repository failure'),
      );
    },
  );
}

class _FakeTokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'test-token';

  @override
  Future<void> deleteAccessToken() async {}
}
