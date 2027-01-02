import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';

void main() {
  late _SessionTokens session;

  setUp(() => session = _SessionTokens('test-token'));

  ApiClient createClient(MockClientHandler handler) {
    final client = ApiClient(
      sessionTokens: session,
      httpClient: MockClient(handler),
      gatewayBase: () => 'https://gateway.example',
    );
    addTearDown(client.close);
    return client;
  }

  test(
    'constructs an authenticated GET with encoded query parameters',
    () async {
      final client = createClient((request) async {
        expect(request.url.host, 'gateway.example');
        expect(request.url.path, '/search');
        expect(request.url.queryParameters, {'q': 'a & b'});
        expect(request.headers['authorization'], 'Bearer test-token');
        expect(request.headers['accept'], 'application/json');
        return http.Response('[]', 200);
      });

      expect(
        await client.get('/search', queryParameters: {'q': 'a & b'}),
        isA<http.Response>().having((r) => r.body, 'body', '[]'),
      );
    },
  );

  test('does not send an authenticated request when no token exists', () async {
    session.token = null;
    final client = createClient((_) async => fail('Unexpected HTTP request'));

    await expectLater(client.get('/protected'), throwsA(isA<AuthException>()));
    expect(session.deletions, 0);
  });

  test('an anonymous JSON request does not read or send the token', () async {
    final client = createClient((request) async {
      expect(request.method, 'POST');
      expect(request.headers['authorization'], isNull);
      expect(jsonDecode(request.body), {'code': 'test'});
      return http.Response('{}', 200);
    });

    await client.post('/login', body: {'code': 'test'}, requiresAuth: false);
    expect(session.reads, 0);
  });

  test(
    'a 401 clears the session even when listed as an allowed status',
    () async {
      final client = createClient((_) async => http.Response('{}', 401));

      await expectLater(
        client.get('/protected', allowErrorStatuses: {401}),
        throwsA(isA<AuthException>()),
      );
      expect(session.token, isNull);
      expect(session.deletions, 1);
    },
  );

  test('allows explicit error statuses and maps other HTTP errors', () async {
    final client = createClient(
      (_) async => http.Response('{"detail":"A meaningful error"}', 404),
    );

    final allowed = await client.get('/missing', allowErrorStatuses: {404});
    expect(allowed.statusCode, 404);
    await expectLater(
      client.get('/missing'),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          'A meaningful error',
        ),
      ),
    );
  });

  test(
    'multipart requests use the same authentication and error handling',
    () async {
      final client = createClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.headers['authorization'], 'Bearer test-token');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data'),
        );
        expect(request.body, contains('name="title"'));
        return http.Response('', 401);
      });

      await expectLater(
        client.multipart('patch', '/attachment', fields: {'title': 'Draft'}),
        throwsA(isA<AuthException>()),
      );
      expect(session.deletions, 1);
    },
  );

  test('maps request timeout to a network exception', () async {
    final response = Completer<http.Response>();
    final client = createClient((_) => response.future);

    await expectLater(
      client.get('/slow', timeout: Duration.zero),
      throwsA(isA<NetworkException>()),
    );
    response.complete(http.Response('{}', 200));
  });

  test('maps connection failures without invalidating the session', () async {
    final client = createClient(
      (_) async => throw http.ClientException('Offline'),
    );

    await expectLater(client.get('/request'), throwsA(isA<NetworkException>()));
    await expectLater(
      client.multipart('POST', '/file', fields: {}),
      throwsA(isA<NetworkException>()),
    );
    expect(session.deletions, 0);
  });

  test(
    'coalesces concurrent identical GET requests and drops cache after POST',
    () async {
      var getCalls = 0;
      final first = Completer<http.Response>();
      final client = createClient((request) async {
        if (request.method == 'GET') {
          getCalls++;
          if (getCalls == 1) return first.future;
          return http.Response('{"v":2}', 200);
        }
        return http.Response('{}', 200);
      });

      final a = client.get('/items');
      final b = client.get('/items');
      await Future<void>.delayed(Duration.zero);
      expect(getCalls, 1);

      await client.post('/items', body: {'x': 1});
      final c = client.get('/items');

      first.complete(http.Response('{"v":1}', 200));
      expect((await a).body, '{"v":1}');
      expect((await b).body, '{"v":1}');
      expect((await c).body, '{"v":2}');
      expect(getCalls, 2);
    },
  );

  test('a 401 announces the expired session once', () async {
    final client = createClient((_) async => http.Response('{}', 401));
    var expired = 0;
    final subscription = client.sessionExpired.listen((_) => expired++);
    addTearDown(subscription.cancel);
    await Future.wait([
      for (final path in ['/a', '/b', '/c'])
        expectLater(client.get(path), throwsA(isA<AuthException>())),
    ]);
    await Future<void>.delayed(Duration.zero);
    expect(expired, greaterThanOrEqualTo(1));
    expect(session.token, isNull);
    final before = expired;
    await expectLater(client.get('/d'), throwsA(isA<AuthException>()));
    await Future<void>.delayed(Duration.zero);
    expect(expired, before);
  });

  test('a late 401 for an old token keeps the new session', () async {
    final response = Completer<http.Response>();
    final client = createClient((_) => response.future);
    var expired = 0;
    final subscription = client.sessionExpired.listen((_) => expired++);
    addTearDown(subscription.cancel);
    final request = client.get('/slow');
    await Future<void>.delayed(Duration.zero);
    session.token = 'fresh-token';
    response.complete(http.Response('{}', 401));
    await expectLater(request, throwsA(isA<AuthException>()));
    await Future<void>.delayed(Duration.zero);
    expect(session.token, 'fresh-token');
    expect(expired, 0);
  });

  test('maps TLS and socket errors to network exceptions', () async {
    for (final error in [
      const HandshakeException('certificate'),
      const SocketException('reset'),
    ]) {
      final client = createClient((_) async => throw error);
      await expectLater(
        client.get('/request'),
        throwsA(isA<NetworkException>()),
      );
    }
  });

  test('a missing upload file is reported without a request', () async {
    final client = createClient((_) async => fail('Unexpected HTTP request'));
    await expectLater(
      client.multipart(
        'POST',
        '/file',
        fields: const {},
        fileField: 'file',
        filePath: 'missing/никогда.pdf',
      ),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          contains('прочитать файл'),
        ),
      ),
    );
  });
}

class _SessionTokens implements SessionTokenAccess {
  _SessionTokens(this.token);

  String? token;
  int reads = 0;
  int deletions = 0;

  @override
  Future<String?> readAccessToken() async {
    reads++;
    return token;
  }

  @override
  Future<void> deleteAccessToken() async {
    deletions++;
    token = null;
  }
}
