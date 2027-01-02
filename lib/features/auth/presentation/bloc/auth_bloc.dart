import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../domain/usecases/check_auth_status.dart';
import '../../domain/usecases/login_with_microsoft.dart';
import '../../domain/usecases/logout.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required LoginWithMicrosoft loginWithMicrosoft,
    required CheckAuthStatus checkAuthStatus,
    required Logout logout,
    Stream<void> sessionExpired = const Stream.empty(),
  }) : _loginWithMicrosoft = loginWithMicrosoft,
       _checkAuthStatus = checkAuthStatus,
       _logout = logout,
       super(const AuthInitial()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthSessionExpired>(_onSessionExpired);
    _expired = sessionExpired.listen((_) {
      if (!isClosed) add(const AuthSessionExpired());
    });
  }

  final LoginWithMicrosoft _loginWithMicrosoft;
  final CheckAuthStatus _checkAuthStatus;
  final Logout _logout;
  late final StreamSubscription<void> _expired;

  @override
  Future<void> close() {
    unawaited(_expired.cancel());
    return super.close();
  }

  void _onSessionExpired(AuthSessionExpired event, Emitter<AuthState> emit) {
    if (state is! AuthAuthenticated) return;
    emit(const AuthUnauthenticated(message: 'Сессия истекла. Войдите снова.'));
  }

  Future<void> _onCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    final signedIn = state is AuthAuthenticated;
    if (!signedIn) emit(const AuthLoading());

    final result = await _checkAuthStatus(const NoParams());
    if (signedIn && state is! AuthAuthenticated) return;

    result.fold((failure) {
      if (failure is NotAuthenticatedFailure) {
        emit(const AuthUnauthenticated());
      } else if (!signedIn) {
        emit(AuthFailureState(failure.message));
        emit(AuthUnauthenticated(message: failure.message, canRestore: true));
      }
    }, (user) => emit(AuthAuthenticated(user)));
  }

  Future<void> _onLoginRequested(
    AuthLoginRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());

    final result = await _loginWithMicrosoft(const NoParams());

    result.fold(
      (failure) => emit(AuthFailureState(failure.message)),
      (user) => emit(AuthAuthenticated(user)),
    );
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());

    final result = await _logout(const NoParams());

    result.fold((failure) {
      emit(AuthFailureState(failure.message));
      emit(const AuthUnauthenticated());
    }, (_) => emit(const AuthUnauthenticated()));
  }
}
