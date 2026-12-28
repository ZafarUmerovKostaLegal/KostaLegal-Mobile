import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/splash_page.dart';
import '../../features/home/presentation/hub_badges_cubit.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/info/presentation/pages/help_page.dart';
import '../../features/info/presentation/pages/rules_page.dart';
import '../shell/app_shell.dart';
import '../shell/shell_modal_scrim.dart';
import 'app_routes.dart';
import 'auth_page_transitions.dart';
import 'auth_redirect.dart';
import 'feature_routes.dart';
import 'section_page.dart';

class GoRouterAuthRefresh extends ChangeNotifier {
  GoRouterAuthRefresh(AuthBloc bloc) {
    _subscription = bloc.stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _subscription;

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }
}

GoRouter createAppRouter({
  required AuthBloc authBloc,
  required GoRouterAuthRefresh refreshListenable,
  required GetIt container,
}) {
  final shellModals = ShellModalObserver();
  return GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshListenable,
    debugLogDiagnostics: kDebugMode,
    redirect: (context, state) =>
        authRedirect(authBloc.state, state.matchedLocation),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        pageBuilder: (context, state) =>
            authTransitionPage(key: state.pageKey, child: const SplashPage()),
      ),
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: (context, state) =>
            authTransitionPage(key: state.pageKey, child: const LoginPage()),
      ),
      ShellRoute(
        observers: [shellModals],
        builder: (context, state, child) =>
            AppShell(modals: shellModals, child: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            pageBuilder: (context, state) => HomeTransitionPage(
              key: state.pageKey,
              child: BlocProvider<HubBadgesCubit>.value(
                value: container(),
                child: HomePage(tileOrder: container(), santa: container()),
              ),
            ),
          ),
          timeTrackingRoute(container),
          expensesRoute(container),
          todoRoute(container),
          ticketsRoute(container),
          ticketDetailRoute(container),
          correspondenceRoute(container),
          accountingRoute(container),
          chatRoute(container),
          vacationRoute(container),
          inventoryRoute(container),
          adminRoute(container),
          attendanceRoute(container),
          callScheduleRoute(container),
          GoRoute(
            path: AppRoutes.rules,
            pageBuilder: (context, state) =>
                sectionPage(state, const RulesPage()),
          ),
          contactsRoute(container),
          legalHubRoute(container),
          fileManagerRoute(container),
          hrRoute(container),
          internalCommunicationRoute(container),
          faqRoute(),
          outlookPairRoute(container),
          itSecurityRoute(container),
          GoRoute(
            path: AppRoutes.help,
            pageBuilder: (context, state) =>
                sectionPage(state, const HelpPage()),
          ),
        ],
      ),
    ],
  );
}
