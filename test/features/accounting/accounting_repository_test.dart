import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/accounting/data/accounting_repository_impl.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';

AccountingRepositoryImpl _repo(MockClient client) => AccountingRepositoryImpl(
  apiClient: ApiClient(
    sessionTokens: _Tokens(),
    gatewayBase: () => 'https://example.test',
    httpClient: client,
  ),
);

void main() {
  group('decodeRegistryYears', () {
    test('keeps valid entries and fills defaults', () {
      final years = decodeRegistryYears({
        'years': [
          {
            'id': '2026-system',
            'sheetName': '2026 (система)',
            'mode': 'system',
            'rowCount': 37,
          },
          {'id': '2025', 'mode': 'archive', 'rowCount': 12.0},
          {'id': 2024},
          'junk',
          null,
        ],
      });
      expect(years.map((y) => y.id), ['2026-system', '2025']);
      expect(years.first.mode, RegistrySheetMode.system);
      expect(years.first.rowCount, 37);
      expect(years.last.sheetName, 'Инвойс 2025');
      expect(years.last.mode, RegistrySheetMode.archive);
      expect(years.last.rowCount, 12);
    });

    test('returns nothing for unexpected payloads', () {
      expect(decodeRegistryYears(const {}), isEmpty);
      expect(decodeRegistryYears(const {'years': 'x'}), isEmpty);
    });
  });

  group('decodeRegistrySheet', () {
    test('stringifies cells, assigns ids and normalizes codes', () {
      final sheet = decodeRegistrySheet('2026', {
        'year': '2026',
        'sheetName': 'Инвойс 2026',
        'mode': 'active',
        'rows': [
          {'seqNo': 41, 'amount': 12500.5, 'currency': 'usz', 'partner': 'aa'},
          'junk',
          {'id': 'sys-7', 'details': null, 'invoiceId': 'inv-7'},
        ],
      });
      expect(sheet.year, '2026');
      expect(sheet.sheetName, 'Инвойс 2026');
      expect(sheet.mode, RegistrySheetMode.active);
      expect(sheet.rows, hasLength(2));
      expect(sheet.rows.first, {
        'seqNo': '41',
        'amount': '12500.5',
        'currency': 'UZS',
        'partner': 'AAA',
        'id': 'row-1',
      });
      expect(sheet.rows.last['id'], 'sys-7');
      expect(sheet.rows.last['details'], '');
      expect(sheet.rows.last['invoiceId'], 'inv-7');
    });

    test('falls back to the requested year when fields are missing', () {
      final sheet = decodeRegistrySheet('checklist', const {});
      expect(sheet.year, 'checklist');
      expect(sheet.sheetName, 'check list');
      expect(sheet.mode, RegistrySheetMode.active);
      expect(sheet.rows, isEmpty);
    });
  });

  group('AccountingRepositoryImpl', () {
    test('requests the years endpoint', () async {
      final repo = _repo(
        MockClient((request) async {
          expect(request.method, 'GET');
          expect(
            request.url.path,
            '/api/v1/time-tracking/invoice-registry/years',
          );
          expect(request.headers['Authorization'], 'Bearer test-token');
          return http.Response(
            '{"years":[{"id":"2026","sheetName":"Инвойс 2026","rowCount":3}]}',
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final years = await repo.registryYears();
      expect(years.single.id, '2026');
      expect(years.single.rowCount, 3);
    });

    test('encodes the year in the sheet path', () async {
      final repo = _repo(
        MockClient((request) async {
          expect(
            request.url.path,
            '/api/v1/time-tracking/invoice-registry/2026-system',
          );
          return http.Response(
            '{"year":"2026-system","mode":"system","rows":[{"id":"sys-1"}]}',
            200,
          );
        }),
      );
      final sheet = await repo.registrySheet('2026-system');
      expect(sheet.mode, RegistrySheetMode.system);
      expect(sheet.rows.single['id'], 'sys-1');
    });

    test('empty bodies decode to empty results', () async {
      final repo = _repo(MockClient((_) async => http.Response('', 200)));
      expect(await repo.registryYears(), isEmpty);
      expect((await repo.registrySheet('2025')).rows, isEmpty);
    });

    test('server errors surface as exceptions', () async {
      final repo = _repo(
        MockClient((_) async => http.Response('{"detail":"forbidden"}', 403)),
      );
      await expectLater(repo.registrySheet('2026'), throwsA(isA<Exception>()));
    });

    test('a non-object body is treated as empty', () async {
      final repo = _repo(MockClient((_) async => http.Response('[]', 200)));
      expect(await repo.registryYears(), isEmpty);
    });

    test('edits go to the manual sheet and the client name endpoint', () async {
      final requests = <http.Request>[];
      final repo = _repo(
        MockClient((request) async {
          requests.add(request);
          return http.Response('{}', 200);
        }),
      );
      await repo.createRow(const {'billedTo': 'Acme'});
      await repo.patchRow('r 1', const {'amount': '10'});
      await repo.saveClientName(const ['i1'], '');
      expect(requests.map((r) => r.method), ['POST', 'PATCH', 'PUT']);
      expect(requests[0].url.path, endsWith('/2026/rows'));
      expect(requests[1].url.path, endsWith('/2026/rows/r%201'));
      expect(requests[1].body, '{"amount":"10"}');
      expect(requests[2].url.path, endsWith('/2026-system/client-name'));
      expect(requests[2].body, '{"invoiceIds":["i1"],"name":""}');
    });
  });
}

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'test-token';

  @override
  Future<void> deleteAccessToken() async {}
}
