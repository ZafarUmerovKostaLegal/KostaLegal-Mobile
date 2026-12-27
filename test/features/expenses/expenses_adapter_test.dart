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

      final created = await repo.create(
        CreateExpenseParams(
          amount: 25,
          description: ' taxi ',
          date: DateTime(2026, 1, 2),
        ),
      );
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
        'exchangeRate': 1,
        'expenseType': 'other',
        'isReimbursable': true,
        'paymentMethod': 'cash',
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
      UpdateExpenseParams(
        amount: 30,
        description: ' taxi ',
        date: DateTime(2026, 1, 2),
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
      'amountUzs': 30,
      'expenseDate': '2026-01-02',
      'comment': 'note',
    });
    for (final request in requests.skip(2)) {
      expect(jsonDecode(request.body), {'comment': 'why'});
    }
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
