import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/router/section_page.dart';
import 'package:kosta_legal/core/shell/app_shell.dart';
import 'package:kosta_legal/core/shell/shell_modal_scrim.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/theme/system_ui.dart';
import 'package:kosta_legal/core/theme/theme_controller.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';
import 'package:provider/provider.dart' show ChangeNotifierProvider;
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends Cubit<AuthState> implements AuthBloc {
  _Auth()
    : super(
        const AuthAuthenticated(
          User(id: 1, email: 'u@example.test', displayName: 'U'),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a dark full screen page gets light status bar icons', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 120, bottom: 60)
      ..viewPadding = const FakeViewPadding(top: 120, bottom: 60);
    addTearDown(tester.view.reset);
    final auth = _Auth();
    addTearDown(auth.close);
    final theme = ThemeController(await SharedPreferences.getInstance());
    addTearDown(theme.dispose);
    final modals = ShellModalObserver();
    final router = GoRouter(
      routes: [
        ShellRoute(
          observers: [modals],
          builder: (_, _, child) => AppShell(modals: modals, child: child),
          routes: [
            GoRoute(
              path: AppRoutes.home,
              pageBuilder: (_, state) => HomeTransitionPage(
                key: state.pageKey,
                child: const Text('home'),
              ),
            ),
            GoRoute(
              path: AppRoutes.todo,
              pageBuilder: (_, state) => sectionPage(
                state,
                const AnnotatedRegion<SystemUiOverlayStyle>(
                  value: AppSystemUi.darkOverlay,
                  child: SizedBox.expand(),
                ),
                fullScreen: true,
              ),
            ),
          ],
        ),
      ],
      initialLocation: AppRoutes.home,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: theme,
        child: BlocProvider<AuthBloc>.value(
          value: auth,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppSystemUi.lightOverlay,
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: router,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
    router.push(AppRoutes.todo);
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);
    router.pop();
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
