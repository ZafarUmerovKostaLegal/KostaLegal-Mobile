import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:kosta_legal/features/auth/data/datasources/microsoft_authorization.dart';

void main() {
  setUp(() {
    dotenv.testLoad(
      fileInput: '''
GATEWAY_BASE_URL=https://gateway.example.test
AUTH_REDIRECT_URI=example://login
AZURE_CLIENT_ID=sample-client
AZURE_TENANT_ID=sample-tenant
''',
    );
  });

  test('native adapter returns the PKCE verifier to the exchange flow', () async {
    final oauth = _OAuth((request) async {
      expect(request.clientId, 'sample-client');
      expect(request.redirectUrl, 'example://login');
      expect(request.promptValues, ['select_account']);
      expect(request.scopes, containsAll(['openid', 'profile']));
      expect(
        request.serviceConfiguration?.authorizationEndpoint,
        'https://login.microsoftonline.com/sample-tenant/oauth2/v2.0/authorize',
      );
      return const AuthorizationResponse(
        authorizationCode: 'code',
        codeVerifier: 'verifier',
      );
    });

    final result = await NativeMicrosoftAuthorization(
      appAuth: oauth,
    ).obtainAuthorizationCode();

    expect(result.code, 'code');
    expect(result.codeVerifier, 'verifier');
    expect(result.redirectUri, 'example://login');
  });

  test(
    'closing the Microsoft sign-in window reports a cancelled login',
    () async {
      final oauth = _OAuth(
        (_) async => throw FlutterAppAuthUserCancelledException(
          code: 'authorize_and_exchange_code_failed',
          message: 'org.openid.appauth.general error -3',
          platformErrorDetails: FlutterAppAuthPlatformErrorDetails(
            type: '0',
            code: '-3',
          ),
        ),
      );

      await expectLater(
        NativeMicrosoftAuthorization(appAuth: oauth).obtainAuthorizationCode(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Вход отменён',
          ),
        ),
      );
    },
  );

  test(
    'native platform error becomes a domain-readable auth failure',
    () async {
      final oauth = _OAuth(
        (_) async => throw PlatformException(code: 'null_intent'),
      );

      await expectLater(
        NativeMicrosoftAuthorization(appAuth: oauth).obtainAuthorizationCode(),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('Null intent'),
          ),
        ),
      );
    },
  );

  test(
    'gateway exchange preserves both redirect and PKCE field aliases',
    () async {
      final mock = MockClient((request) async {
        expect(request.url.path, '/api/v1/auth/azure/exchange');
        expect(request.headers['authorization'], isNull);
        expect(jsonDecode(request.body), {
          'code': 'code',
          'redirect_uri': 'example://login',
          'redirectUri': 'example://login',
          'code_verifier': 'verifier',
          'codeVerifier': 'verifier',
        });
        return http.Response('{"access_token":"sample-token"}', 200);
      });
      final api = ApiClient(sessionTokens: _NoSession(), httpClient: mock);
      addTearDown(api.close);
      final gateway = AuthRemoteDataSourceImpl(
        apiClient: api,
        httpClient: mock,
      );
      final token = await gateway.exchangeCode(
        const AzureAuthCodeResult(
          code: 'code',
          redirectUri: 'example://login',
          codeVerifier: 'verifier',
        ),
      );

      expect(token, 'sample-token');
    },
  );

  test(
    'gateway exchange converts offline and malformed replies to typed failures',
    () async {
      final mock = MockClient(
        (_) async => throw http.ClientException('Offline'),
      );
      final api = ApiClient(sessionTokens: _NoSession(), httpClient: mock);
      addTearDown(api.close);
      const code = AzureAuthCodeResult(
        code: 'code',
        redirectUri: 'example://login',
      );

      await expectLater(
        AuthRemoteDataSourceImpl(
          apiClient: api,
          httpClient: mock,
        ).exchangeCode(code),
        throwsA(isA<NetworkException>()),
      );
      final invalid = MockClient(
        (_) async => http.Response('<html>error</html>', 200),
      );
      addTearDown(invalid.close);
      await expectLater(
        AuthRemoteDataSourceImpl(
          apiClient: api,
          httpClient: invalid,
        ).exchangeCode(code),
        throwsA(isA<ServerException>()),
      );
    },
  );
}

class _OAuth extends Fake implements FlutterAppAuth {
  _OAuth(this._authorize);

  final Future<AuthorizationResponse> Function(AuthorizationRequest) _authorize;

  @override
  Future<AuthorizationResponse> authorize(AuthorizationRequest request) =>
      _authorize(request);
}

class _NoSession implements SessionTokenAccess {
  @override
  Future<void> deleteAccessToken() async =>
      fail('Not an authenticated request');

  @override
  Future<String?> readAccessToken() async =>
      fail('Not an authenticated request');
}
