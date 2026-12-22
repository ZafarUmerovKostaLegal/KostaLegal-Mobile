import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/section_page.dart';
import 'package:kosta_legal/core/widgets/create_on_open.dart';

const _midway = Duration(milliseconds: 100);

void main() {
  testWidgets('a section slides in from the right and back out', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.push('/section');
    await tester.pump();
    await tester.pump(_midway);
    expect(find.text('home'), findsOneWidget);
    expect(_left(tester, 'section'), greaterThan(0));
    await tester.pumpAndSettle();
    expect(_left(tester, 'section'), 0);

    router.pop();
    await tester.pump();
    await tester.pump(_midway);
    expect(find.text('home'), findsOneWidget);
    expect(_left(tester, 'section'), greaterThan(0));
    await tester.pumpAndSettle();
    expect(find.text('section'), findsNothing);
    expect(_left(tester, 'home'), 0);
  });

  testWidgets('go home over a stack closes the section like a pop', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.push('/section');
    await tester.pumpAndSettle();
    router.go('/');
    await tester.pump();
    await tester.pump(_midway);
    expect(_left(tester, 'section'), greaterThan(0));
    await tester.pumpAndSettle();
    expect(find.text('section'), findsNothing);
  });

  testWidgets('home without a stack below enters from the left', (
    tester,
  ) async {
    final router = await _pump(tester, initial: '/section');
    expect(find.text('home'), findsNothing);
    router.go('/');
    await tester.pump();
    await tester.pump(_midway);
    expect(find.text('section'), findsOneWidget);
    expect(_left(tester, 'home'), lessThan(0));
    await tester.pumpAndSettle();
    expect(_left(tester, 'home'), 0);
    expect(find.text('section'), findsNothing);
  });

  testWidgets('pages are opaque so content does not show through', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.push('/section');
    await tester.pumpAndSettle();
    final surface = tester.widget<ColoredBox>(
      find
          .ancestor(of: find.text('section'), matching: find.byType(ColoredBox))
          .first,
    );
    expect(surface.color.a, 1);
  });

  testWidgets('a create form waits for the transition to finish', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.push('/create');
    await tester.pump();
    await tester.pump(_midway);
    expect(_CreatePageState.opened, 0);
    await tester.pumpAndSettle();
    expect(_CreatePageState.opened, 1);
  });

  testWidgets('a create form does not open when the page is left early', (
    tester,
  ) async {
    final router = await _pump(tester);
    router.push('/create');
    await tester.pump();
    await tester.pump(_midway);
    router.pop();
    await tester.pumpAndSettle();
    expect(_CreatePageState.opened, 0);
    expect(tester.takeException(), isNull);
  });
}

double _left(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dx;

Future<GoRouter> _pump(WidgetTester tester, {String initial = '/'}) async {
  _CreatePageState.opened = 0;
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/',
        pageBuilder: (_, state) =>
            HomeTransitionPage(key: state.pageKey, child: const Text('home')),
      ),
      GoRoute(
        path: '/section',
        pageBuilder: (_, state) => sectionPage(state, const Text('section')),
      ),
      GoRoute(
        path: '/create',
        pageBuilder: (_, state) => sectionPage(state, const _CreatePage()),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
  return router;
}

class _CreatePage extends StatefulWidget {
  const _CreatePage();

  @override
  State<_CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<_CreatePage> with CreateOnOpen {
  static int opened = 0;

  @override
  bool get createOnOpen => true;

  @override
  Widget build(BuildContext context) {
    openCreateOnce(() => opened++);
    return const Text('create');
  }
}
