import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/router/section_page.dart';
import 'package:kosta_legal/core/shell/shell_header_inset.dart';

void main() {
  test('only the chat and the todo list hide the app header', () {
    expect(AppRoutes.isFullScreen(AppRoutes.todo), isTrue);
    expect(AppRoutes.isFullScreen('${AppRoutes.kostaDaily}/chats/1'), isTrue);
    expect(AppRoutes.isFullScreen('${AppRoutes.todo}-other'), isFalse);
    expect(AppRoutes.isFullScreen(AppRoutes.home), isFalse);
    expect(AppRoutes.isFullScreen(AppRoutes.expenses), isFalse);
  });

  testWidgets('a full screen section starts at the top of the screen', (
    tester,
  ) async {
    for (final fullScreen in [true, false]) {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) => sectionPage(
              state,
              const SizedBox.expand(key: ValueKey('page')),
              fullScreen: fullScreen,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          key: ValueKey(fullScreen),
          routerConfig: router,
          builder: (_, child) =>
              ShellHeaderInset(height: 90, statusBar: 30, child: child!),
        ),
      );
      await tester.pumpAndSettle();
      final page = find.byKey(const ValueKey('page'));
      expect(tester.getTopLeft(page).dy, fullScreen ? 0 : 90);
      expect(
        MediaQuery.paddingOf(tester.element(page)).top,
        fullScreen ? 30 : 0,
      );
    }
  });
}
