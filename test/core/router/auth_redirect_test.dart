import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/router/auth_redirect.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';

void main() {
  const protected = AppRoutes.timeTrackingReportPreview;

  test('waits at splash until the first authentication check starts', () {
    const state = AuthInitial();
    expect(authRedirect(state, AppRoutes.splash), isNull);
    expect(authRedirect(state, AppRoutes.login), AppRoutes.splash);
    expect(authRedirect(state, protected), AppRoutes.splash);
  });

  test('only exposes splash and login for an inactive session', () {
    const states = [
      AuthLoading(),
      AuthUnauthenticated(),
      AuthFailureState('Offline'),
    ];
    for (final state in states) {
      expect(authRedirect(state, AppRoutes.splash), isNull);
      expect(authRedirect(state, AppRoutes.login), isNull);
      expect(authRedirect(state, protected), AppRoutes.login);
    }
  });

  test('preserves authenticated routes and redirects login to home', () {
    const state = AuthAuthenticated(
      User(
        id: 1,
        email: 'user@example.test',
        displayName: 'Test User',
        timeTrackingRole: 'manager',
      ),
    );
    expect(authRedirect(state, AppRoutes.splash), isNull);
    expect(authRedirect(state, AppRoutes.login), AppRoutes.home);
    expect(authRedirect(state, protected), isNull);
  });

  test('sends users without module access home', () {
    const state = AuthAuthenticated(
      User(id: 1, email: 'user@example.test', displayName: 'Test User'),
    );
    expect(authRedirect(state, protected), AppRoutes.home);
    expect(authRedirect(state, AppRoutes.home), isNull);
  });
}
