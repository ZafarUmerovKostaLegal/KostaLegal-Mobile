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

  setUp(() {
    repository = _Repository();
    bloc = AuthBloc(
      checkAuthStatus: CheckAuthStatus(repository),
      loginWithMicrosoft: LoginWithMicrosoft(repository),
      logout: Logout(repository),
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
        const AuthUnauthenticated(),
      ]);
    },
  );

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
