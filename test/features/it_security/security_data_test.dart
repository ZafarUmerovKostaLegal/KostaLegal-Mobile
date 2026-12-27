import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/it_security/data/security_parsers.dart';
import 'package:kosta_legal/features/it_security/data/security_reports_impl.dart';
import 'package:kosta_legal/features/it_security/data/security_repository_impl.dart';
import 'package:kosta_legal/features/it_security/data/security_user_store.dart';
import 'package:kosta_legal/features/it_security/domain/security_logic.dart';
import 'package:kosta_legal/features/it_security/domain/security_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'security_test_support.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final requests = <http.Request>[];
  late http.Response Function(http.Request request) answer;
  late SecurityRepositoryImpl repository;

  setUp(() {
    requests.clear();
    repository = SecurityRepositoryImpl(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://gw.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          return answer(request);
        }),
      ),
    );
  });

  test('reads events', () async {
    answer = (_) => _json({
      'items': [
        {
          'id': 'abc',
          'host': 'PC-1',
          'windowsUser': r'KL\ivan',
          'occurredAt': '2026-10-26T09:15:00Z',
          'process': 'Telegram.exe',
          'resource': 'Telegram',
          'filePath': r'C:\Users\ivan\a.pdf',
          'fileName': 'a.pdf',
          'kind': 'new',
          'status': 'allowed',
          'channel': 'net',
          'note': 'n\u0000',
          'fileSize': 12,
          'hasFile': true,
        },
        {'id': ''},
        5,
      ],
    });
    final row = (await repository.events()).single;
    expect(
      requests.single.url.toString(),
      'https://gw.test/api/v1/file-guard/events?limit=500',
    );
    expect(row.user, ivan);
    expect(row.at, DateTime.utc(2026, 10, 26, 9, 15).toLocal());
    expect(row.folder, r'C:\Users\ivan');
    expect(
      (row.kind, row.status, row.channel),
      (GuardKind.created, GuardStatus.allowed, GuardChannel.net),
    );
    expect((row.note, row.size, row.hasFile), ('n', 12, true));
  });

  test('fills gaps like the web version', () {
    GuardEvent parse(Map<String, Object?> row) => parseGuardEvents([
      {'id': '1', ...row},
    ]).single;
    final empty = parse(const {});
    expect((empty.name, empty.user.login), ('файл', 'unknown'));
    expect((empty.kind, empty.status), (GuardKind.send, GuardStatus.blocked));
    expect(empty.at, isNull);
    expect(
      parse(const {'process': 'chrome.exe'}).channel,
      GuardChannel.browser,
    );
    expect(parse(const {'process': 'telegram'}).channel, GuardChannel.telegram);
    expect(parse(const {'kind': 'clip'}).channel, GuardChannel.clip);
    expect(parse(const {}).channel, GuardChannel.fs);
  });

  test('opens a file by a safe path and name', () async {
    answer = (_) => http.Response.bytes([1], 200);
    final file = await repository.file('../x', r'..\a.txt');
    expect(file.name, 'a.txt');
    expect(
      requests.single.url.toString(),
      'https://gw.test/api/v1/file-guard/events/..%2Fx/file',
    );
  });

  test('reads and saves limits', () async {
    answer = (_) => _json({
      'items': [
        {'host': '*', 'windowsUser': '*', 'dailyLimitMb': 100},
        {'host': 'PC-1', 'windowsUser': r'KL\ivan', 'dailyLimitMb': 0},
      ],
    });
    final limits = await repository.limits();
    expect(sharedLimit(limits), 100);
    expect(userLimit(limits, ivan), 0);
    answer = (_) => _json({'removed': true});
    await repository.saveLimit(GuardLimit.of(ivan, null));
    expect(requests.last.method, 'PUT');
    expect(jsonDecode(requests.last.body), {
      'host': 'PC-1',
      'windowsUser': r'KL\ivan',
      'dailyLimitMb': null,
    });
  });

  test('reads the storage and drops rows with a strange id', () async {
    answer = (_) => _json({
      'totalBytes': 9000,
      'items': [
        {
          'id': firstId,
          'fileName': 'a.pdf',
          'fileSize': 2048,
          'host': 'PC-1',
          'windowsUser': r'KL\ivan',
          'occurredAt': '2026-10-04T08:00:00Z',
          'copies': 2,
          'users': [
            {'host': 'PC-2', 'windowsUser': r'KL\petr'},
          ],
        },
        {'id': '../evil'},
      ],
    });
    final storage = await repository.storage();
    expect(storage.total, 9000);
    expect(storage.files.single.users, [petr]);
    expect(storage.files.single.copies, 2);
    expect(
      parseGuardStorage({
        'items': [
          {'id': firstId, 'fileSize': 5, 'copies': -1},
        ],
      }),
      isA<GuardStorage>()
          .having((s) => s.total, 'total', 5)
          .having((s) => s.files.single.copies, 'copies', 1),
    );
  });

  test('deletes in portions of two hundred', () async {
    answer = (_) => _json({'removedFiles': 1});
    final ids = [
      for (var i = 0; i < 201; i++)
        '11111111-1111-1111-1111-${'$i'.padLeft(12, '0')}',
    ];
    await repository.deleteFiles([...ids, ids.first, 'bad']);
    expect(
      [
        for (final request in requests)
          (jsonDecode(request.body)['ids'] as List).length,
      ],
      [200, 1],
    );
    expect(requests.first.url.path, '/api/v1/file-guard/storage/remove');
    requests.clear();
    await expectLater(
      repository.deleteFiles(['bad']),
      throwsA(isA<ServerException>()),
    );
    expect(requests, isEmpty);
  });

  test('explains an unavailable service', () async {
    answer = (_) => _json({'detail': 'File guard service unavailable'}, 503);
    await expectLater(
      repository.events(),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          'Служба защиты файлов временно недоступна',
        ),
      ),
    );
  });

  test('remembers the chosen user', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SecurityUserPrefs(await SharedPreferences.getInstance());
    expect(store.read(), isNull);
    await store.write('a|b');
    expect(store.read(), 'a|b');
    await store.write(null);
    expect(store.read(), isNull);
  });

  test('makes a pdf even for a full journal', () async {
    final rows = [
      for (var i = 0; i < eventFeedLimit; i++)
        event('$i', name: 'Файл $i ${'длинное имя ' * 8}'),
    ];
    final file = await SecurityReportsImpl().pdf(
      securityReport(rows, const GuardFilter(), today),
    );
    expect(utf8.decode(file.bytes.sublist(0, 4)), '%PDF');
    expect(file.name, 'Отчет_все_26.10.2026.pdf');
  });
}
