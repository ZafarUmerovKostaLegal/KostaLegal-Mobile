import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/domain/repositories/auth_repository.dart';
import 'package:kosta_legal/features/auth/domain/usecases/check_auth_status.dart';
import 'package:kosta_legal/features/auth/domain/usecases/login_with_microsoft.dart';
import 'package:kosta_legal/features/auth/domain/usecases/logout.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_event.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';

const _user = User(id: 1, email: 'user@example.test', displayName: 'Test User');

void main() {
  late _Repository repository;
  late AuthBloc bloc;
  late StreamController<void> expired;

  setUp(() {
    repository = _Repository();
    expired = StreamController<void>.broadcast();
    addTearDown(expired.close);
    bloc = AuthBloc(
      checkAuthStatus: CheckAuthStatus(repository),
      loginWithMicrosoft: LoginWithMicrosoft(repository),
      logout: Logout(repository),
      sessionExpired: expired.stream,
    );
    addTearDown(bloc.close);
  });

  Future<void> check(AuthEvent event, List<AuthState> states) async {
    final expectation = expectLater(bloc.stream, emitsInOrder(states));
    bloc.add(event);
    await expectation;
  }

  test('startup restores a valid session', () async {
    repository.status = const Right(_user);
    await check(const AuthCheckRequested(), [
      const AuthLoading(),
      const AuthAuthenticated(_user),
    ]);
  });

  test('startup with no session does not emit an error', () async {
    await check(const AuthCheckRequested(), [
      const AuthLoading(),
      const AuthUnauthenticated(),
    ]);
  });

  test(
    'startup reports a network error and falls back to logged out',
    () async {
      repository.status = const Left(NetworkFailure('Offline'));
      await check(const AuthCheckRequested(), [
        const AuthLoading(),
        const AuthFailureState('Offline'),
        const AuthUnauthenticated(message: 'Offline', canRestore: true),
      ]);
    },
  );

  test('an expired session signs the user out with an explanation', () async {
    await check(const AuthLoginRequested(), [
      const AuthLoading(),
      const AuthAuthenticated(_user),
    ]);
    final expectation = expectLater(
      bloc.stream,
      emits(
        const AuthUnauthenticated(message: 'Сессия истекла. Войдите снова.'),
      ),
    );
    expired
      ..add(null)
      ..add(null);
    await expectation;
    expect(bloc.state, isA<AuthUnauthenticated>());
  });

  test('an expired session is ignored while nobody is signed in', () async {
    expired.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state, const AuthInitial());
  });

  test('a profile refresh keeps the user when the network fails', () async {
    await check(const AuthLoginRequested(), [
      const AuthLoading(),
      const AuthAuthenticated(_user),
    ]);
    final states = <AuthState>[];
    final subscription = bloc.stream.listen(states.add);
    repository.status = const Left(NetworkFailure('Offline'));
    bloc.add(const AuthCheckRequested());
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await subscription.cancel();
    expect(states, isEmpty);
    expect(bloc.state, const AuthAuthenticated(_user));
  });

  test('login can be retried after failure', () async {
    repository.login = const Left(AuthFailure('Login failed'));
    await check(const AuthLoginRequested(), [
      const AuthLoading(),
      const AuthFailureState('Login failed'),
    ]);
    repository.login = const Right(_user);
    await check(const AuthLoginRequested(), [
      const AuthLoading(),
      const AuthAuthenticated(_user),
    ]);
  });

  test('logout ends the local session even when the network fails', () async {
    repository.logoutResult = const Left(NetworkFailure('Offline'));
    await check(const AuthLogoutRequested(), [
      const AuthLoading(),
      const AuthFailureState('Offline'),
      const AuthUnauthenticated(),
    ]);
  });
}

class _Repository implements AuthRepository {
  Either<Failure, User> status = const Left(NotAuthenticatedFailure());
  Either<Failure, User> login = const Right(_user);
  Either<Failure, void> logoutResult = const Right(null);

  @override
  Future<Either<Failure, User>> checkAuthStatus() async => status;

  @override
  Future<Either<Failure, User>> loginWithMicrosoft() async => login;

  @override
  Future<Either<Failure, void>> logout() async => logoutResult;
}
