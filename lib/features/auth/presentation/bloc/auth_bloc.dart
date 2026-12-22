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
  }) : _loginWithMicrosoft = loginWithMicrosoft,
       _checkAuthStatus = checkAuthStatus,
       _logout = logout,
       super(const AuthInitial()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
  }

  final LoginWithMicrosoft _loginWithMicrosoft;
  final CheckAuthStatus _checkAuthStatus;
  final Logout _logout;

  Future<void> _onCheckRequested(
    AuthCheckRequested event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());

    final result = await _checkAuthStatus(const NoParams());

    result.fold((failure) {
      if (failure is NotAuthenticatedFailure) {
        emit(const AuthUnauthenticated());
      } else {
        emit(AuthFailureState(failure.message));
        emit(const AuthUnauthenticated());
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
