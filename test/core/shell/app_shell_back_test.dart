import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/router/section_page.dart';
import 'package:kosta_legal/core/shell/app_shell.dart';
import 'package:kosta_legal/core/shell/shell_modal_scrim.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/theme/theme_controller.dart';
import 'package:kosta_legal/core/widgets/app_sheet.dart';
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

final _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

void main() {
  Future<GoRouter> pump(WidgetTester tester, String initial) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 177, bottom: 102)
      ..viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    final auth = _Auth();
    addTearDown(auth.close);
    final theme = ThemeController(await SharedPreferences.getInstance());
    addTearDown(theme.dispose);
    final modals = ShellModalObserver();
    GoRoute page(String path, String text) => GoRoute(
      path: path,
      pageBuilder: (_, state) => sectionPage(
        state,
        Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                Text(text),
                TextButton(
                  onPressed: () => showAppSheet<void>(
                    context: context,
                    builder: (_) => const SizedBox(height: 200),
                  ),
                  child: Text('sheet $text'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
            page(AppRoutes.fileManager, 'files'),
            page(AppRoutes.expenses, 'expenses'),
          ],
        ),
      ],
      initialLocation: initial,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: theme,
        child: BlocProvider<AuthBloc>.value(
          value: auth,
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('the header button returns to the previous page', (tester) async {
    final router = await pump(tester, AppRoutes.home);
    router.push(AppRoutes.fileManager);
    await tester.pumpAndSettle();
    router.push(AppRoutes.expenses);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('files'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  }, variant: _platforms);

  testWidgets('a page opened directly goes back to home', (tester) async {
    await pump(tester, AppRoutes.fileManager);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  }, variant: _platforms);

  testWidgets('the button still works after a sheet was closed', (
    tester,
  ) async {
    final router = await pump(tester, AppRoutes.home);
    router.push(AppRoutes.fileManager);
    await tester.pumpAndSettle();
    await tester.tap(find.text('sheet files'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  }, variant: _platforms);

  testWidgets('the whole button reacts, not only the arrow', (tester) async {
    for (final corner in [
      const Offset(-14, 0),
      const Offset(14, 0),
      const Offset(0, -14),
      const Offset(0, 14),
    ]) {
      final router = await pump(tester, AppRoutes.home);
      router.push(AppRoutes.fileManager);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(find.byTooltip('Back')) + corner);
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget, reason: '$corner');
    }
  }, variant: _platforms);
}
