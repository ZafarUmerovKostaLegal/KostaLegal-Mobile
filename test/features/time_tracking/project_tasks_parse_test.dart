import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/time_tracking/data/datasources/time_entries_remote_data_source.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

void main() {
  test('listProjectTasks parses Decimal string rates from API JSON', () async {
    final client = MockClient((request) async {
      expect(
        request.url.path,
        endsWith('/clients/client%2F1/projects/proj-1/tasks'),
      );
      return http.Response(
        jsonEncode([
          {
            'id': 'task-1',
            'project_id': 'proj-1',
            'name': 'Research',
            'billable_by_default': true,
            'billing_mode': 'hourly',
            'default_billable_rate': '150.00',
            'flat_fee_amount': null,
            'created_at': '2024-01-01T00:00:00Z',
          },
          {
            'id': 'task-2',
            'projectId': 'proj-1',
            'name': 'Flat work',
            'billableByDefault': false,
            'billingMode': 'flat_fee',
            'defaultBillableRate': 0,
            'flatFeeAmount': '2500.5',
            'flatFeeCurrency': 'USD',
            'created_at': '2024-01-01T00:00:00Z',
          },
          {
            'id': 'skip',
            'name': '',
            'billable_by_default': true,
            'billing_mode': 'hourly',
          },
        ]),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final remote = TimeEntriesRemoteDataSourceImpl(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        httpClient: client,
        gatewayBase: () => 'https://example.test',
      ),
    );

    final tasks = await remote.listProjectTasks(
      clientId: 'client/1',
      projectId: 'proj-1',
    );

    expect(tasks, hasLength(2));
    expect(tasks[0].id, 'task-1');
    expect(tasks[0].defaultBillableRate, 150);
    expect(tasks[0].billableByDefault, isTrue);
    expect(tasks[1].id, 'task-2');
    expect(tasks[1].isFlatFee, isTrue);
    expect(tasks[1].flatFeeAmount, 2500.5);
    expect(tasks[1].billableByDefault, isFalse);
  });
}
