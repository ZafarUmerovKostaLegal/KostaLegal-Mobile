import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';

const _items = [
  FloatingNavItem(
    label: 'Время',
    icon: Icons.schedule_outlined,
    selectedIcon: Icons.watch_later_rounded,
  ),
  FloatingNavItem(
    label: 'Отчёты',
    icon: Icons.description_outlined,
    selectedIcon: Icons.description_rounded,
    badgeCount: 120,
  ),
  FloatingNavItem(
    label: 'Статистика',
    icon: Icons.insert_chart_outlined_rounded,
    selectedIcon: Icons.insert_chart_rounded,
  ),
  FloatingNavItem(
    label: 'Расходы',
    icon: Icons.credit_card_outlined,
    selectedIcon: Icons.credit_card_rounded,
  ),
  FloatingNavItem(
    label: 'Ещё',
    icon: Icons.more_horiz_rounded,
    selectedIcon: Icons.more_horiz_rounded,
  ),
];

void main() {
  testWidgets('selecting an item moves the highlight and swaps the icon', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byIcon(Icons.watch_later_rounded), findsOneWidget);
    expect(
      _highlight(tester).contains(tester.getCenter(find.text('Время'))),
      isTrue,
    );

    await tester.tap(find.text('Статистика'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.insert_chart_rounded), findsOneWidget);
    expect(find.byIcon(Icons.schedule_outlined), findsOneWidget);
    expect(
      _highlight(tester).contains(tester.getCenter(find.text('Статистика'))),
      isTrue,
    );
  });

  testWidgets('shows a capped badge only where there is a count', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('99+'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('announces the selected item', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(
      tester.getSemantics(find.text('Время')),
      isSemantics(label: 'Время', isButton: true, isSelected: true),
    );
    semantics.dispose();
  });

  testWidgets('fits a narrow screen with large text', (tester) async {
    await _pump(tester, size: const Size(320, 640), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reports its height to the body it floats over', (tester) async {
    await _pump(tester);
    final inset = MediaQuery.paddingOf(tester.element(find.text('body')));
    final bar = tester.getRect(find.byType(FloatingNavBar));
    expect(inset.bottom, bar.height);
    expect(bar.bottom, 844);
    expect(tester.getBottomLeft(find.text('Время')).dy, lessThan(844 - 24));
  });
}

Rect _highlight(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(FractionallySizedBox),
    matching: find.byType(DecoratedBox),
  ),
);

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(bottom: 24);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  var index = 0;
  await tester.pumpWidget(
    MaterialApp(
      home: StatefulBuilder(
        builder: (context, setState) => Scaffold(
          extendBody: true,
          body: const Text('body'),
          bottomNavigationBar: FloatingNavBar(
            items: _items,
            selectedIndex: index,
            onSelected: (value) => setState(() => index = value),
          ),
        ),
      ),
    ),
  );
}
