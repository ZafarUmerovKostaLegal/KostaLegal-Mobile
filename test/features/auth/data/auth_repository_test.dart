import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:kosta_legal/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:kosta_legal/features/auth/data/datasources/microsoft_authorization.dart';
import 'package:kosta_legal/features/auth/data/models/user_model.dart';
import 'package:kosta_legal/features/auth/data/repositories/auth_repository_impl.dart';

const _code = AzureAuthCodeResult(
  code: 'fake-pkce-code',
  codeVerifier: 'fake-verifier',
  redirectUri: 'app://auth',
);

void main() {
  late List<String> calls;
  late _Authorization authorization;
  late _Local local;
  late _Gateway remote;
  late AuthRepositoryImpl repository;

  setUp(() {
    calls = [];
    authorization = _Authorization(calls);
    local = _Local(calls);
    remote = _Gateway(calls);
    repository = AuthRepositoryImpl(
      authorization: authorization,
      local: local,
      remote: remote,
    );
  });

  test(
    'exchanges the PKCE result and stores the token before fetching user',
    () async {
      final result = await repository.loginWithMicrosoft();

      expect(result.isRight(), isTrue);
      expect(remote.exchanged, same(_code));
      expect(local.token, 'test-access-token');
      expect(calls, ['authorize', 'exchange', 'write', 'user']);
    },
  );

  test(
    'cancelled authorization never calls the gateway or writes a token',
    () async {
      authorization.error = const AuthException('Cancelled');

      expect(
        await repository.loginWithMicrosoft(),
        const Left(AuthFailure('Cancelled')),
      );
      expect(local.token, isNull);
      expect(calls, ['authorize']);
    },
  );

  test('missing session does not contact the gateway', () async {
    expect(
      await repository.checkAuthStatus(),
      const Left(NotAuthenticatedFailure()),
    );
    expect(calls, ['read']);
  });

  test('an expired stored session is cleared', () async {
    local.token = 'expired';
    remote.userError = const AuthException('Expired');

    expect(
      await repository.checkAuthStatus(),
      const Left(NotAuthenticatedFailure()),
    );
    expect(local.token, isNull);
    expect(calls, ['read', 'user', 'delete']);
  });

  test(
    'a network error while restoring a session preserves the token',
    () async {
      local.token = 'existing';
      remote.userError = const NetworkException('Offline');

      expect(
        await repository.checkAuthStatus(),
        const Left(NetworkFailure('Offline')),
      );
      expect(local.token, 'existing');
      expect(calls, ['read', 'user']);
    },
  );

  test('logout clears the token even if the gateway is offline', () async {
    local.token = 'existing';
    remote.logoutError = const NetworkException('Offline');

    expect(await repository.logout(), const Left(NetworkFailure('Offline')));
    expect(local.token, isNull);
    expect(calls, ['read', 'logout', 'delete']);
  });

  test('an unexpected login error becomes a failure', () async {
    authorization.error = const FormatException('broken');
    final result = await repository.loginWithMicrosoft();
    expect(
      result.fold((failure) => failure.message, (_) => null),
      'Не удалось выполнить вход. Попробуйте ещё раз.',
    );
  });

  test('logout clears the token after an unexpected error', () async {
    local.token = 'existing';
    remote.logoutError = const FormatException('broken');
    expect(await repository.logout(), const Left(ServerFailure()));
    expect(local.token, isNull);
  });

  test('a failing token store does not break logout', () async {
    local
      ..token = 'existing'
      ..deleteError = const FormatException('keystore');
    final result = await repository.logout();
    expect(result.isLeft(), isTrue);
  });
}

class _Authorization implements MicrosoftAuthorization {
  _Authorization(this.calls);
  final List<String> calls;
  Exception? error;

  @override
  Future<AzureAuthCodeResult> obtainAuthorizationCode() async {
    calls.add('authorize');
    if (error case final error?) throw error;
    return _code;
  }
}

class _Local implements AuthLocalDataSource {
  _Local(this.calls);
  final List<String> calls;
  String? token;
  Exception? deleteError;

  @override
  Future<String?> readAccessToken() async {
    calls.add('read');
    return token;
  }

  @override
  Future<void> writeAccessToken(String token) async {
    calls.add('write');
    this.token = token;
  }

  @override
  Future<void> deleteAccessToken() async {
    calls.add('delete');
    if (deleteError case final error?) throw error;
    token = null;
  }
}

class _Gateway implements AuthRemoteDataSource {
  _Gateway(this.calls);
  final List<String> calls;
  AzureAuthCodeResult? exchanged;
  Exception? userError;
  Exception? logoutError;

  @override
  Future<String> exchangeCode(AzureAuthCodeResult authCode) async {
    calls.add('exchange');
    exchanged = authCode;
    return 'test-access-token';
  }

  @override
  Future<UserModel> fetchCurrentUser() async {
    calls.add('user');
    if (userError case final error?) throw error;
    return const UserModel(
      id: 1,
      email: 'user@example.test',
      displayName: 'Test User',
    );
  }

  @override
  Future<void> logoutSession() async {
    calls.add('logout');
    if (logoutError case final error?) throw error;
  }
}
