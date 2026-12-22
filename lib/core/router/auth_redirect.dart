import '../../features/auth/presentation/bloc/auth_state.dart';
import 'app_routes.dart';
import 'route_access.dart';

String? authRedirect(AuthState authState, String location) {
  final isSplash = location == AppRoutes.splash;
  final isLogin = location == AppRoutes.login;

  if (authState is AuthInitial) {
    return isSplash ? null : AppRoutes.splash;
  }
  if (authState is! AuthAuthenticated) {
    return isSplash || isLogin ? null : AppRoutes.login;
  }

  if (isLogin) return AppRoutes.home;
  return routeAccessRedirect(authState.user, location);
}
