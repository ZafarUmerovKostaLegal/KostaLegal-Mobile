import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/app_controls.dart';
import 'package:kosta_legal/core/widgets/app_tab_scaffold.dart';
import 'package:kosta_legal/core/widgets/app_toolbar_scaffold.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';

const _tabs = [
  FloatingNavItem(
    label: 'Коллеги',
    icon: Icons.people_outline_rounded,
    selectedIcon: Icons.people_rounded,
  ),
  FloatingNavItem(
    label: 'Клиенты',
    icon: Icons.business_center_outlined,
    selectedIcon: Icons.business_center_rounded,
  ),
];

void main() {
  late List<String> queries;
  late int filters;

  setUp(() {
    queries = [];
    filters = 0;
  });

  AppToolbarRow toolbar() => AppToolbarRow(
    search: AppSearchField(hint: 'Поиск', onChanged: queries.add),
    actions: [
      AppDropButton(label: 'Раздел', tooltip: 'Раздел', onTap: () {}),
      AppToolButton(
        icon: Icons.tune_rounded,
        tooltip: 'Фильтры',
        badge: 2,
        onPressed: () => filters++,
      ),
    ],
  );

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(390, 844),
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(bottom: 24);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: home));
    await tester.pumpAndSettle();
  }

  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('floats at the bottom and reports its height', (tester) async {
    await pump(
      tester,
      AppToolbarScaffold(toolbar: toolbar(), body: const Text('body')),
    );
    final bar = tester.getRect(find.byType(AppBottomToolbar));
    expect(bar.bottom, 844);
    expect(
      MediaQuery.paddingOf(tester.element(find.text('body'))).bottom,
      bar.height,
    );
    expect(tester.getRect(find.byType(TextField)).top, greaterThan(740));
    expect(
      tester.getRect(find.byType(TextField)).bottom,
      lessThanOrEqualTo(820),
    );
    await tester.enterText(find.byType(TextField), 'анна');
    await tester.tap(find.byTooltip('Фильтры'));
    expect(queries, ['анна']);
    expect(filters, 1);
  }, variant: platforms);

  testWidgets('rises above the keyboard', (tester) async {
    await pump(
      tester,
      AppToolbarScaffold(toolbar: toolbar(), body: const Text('body')),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    final field = tester.getRect(find.byType(TextField));
    expect(field.bottom, lessThanOrEqualTo(544));
    expect(field.top, greaterThan(460));
  }, variant: platforms);

  testWidgets('fits a narrow screen with large text', (tester) async {
    await pump(
      tester,
      AppToolbarScaffold(toolbar: toolbar(), body: const Text('body')),
      size: const Size(320, 640),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
  }, variant: platforms);

  testWidgets('a tab scaffold shows the toolbar only without tabs', (
    tester,
  ) async {
    Widget host(List<FloatingNavItem> items) => AppTabScaffold(
      items: items,
      selectedIndex: 0,
      onSelected: (_) {},
      toolbar: toolbar(),
      body: const Text('body'),
    );
    await pump(tester, host([_tabs.first]));
    expect(find.byType(AppBottomToolbar), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
    await pump(tester, host(_tabs));
    expect(find.byType(AppBottomToolbar), findsNothing);
    expect(find.byType(FloatingNavBar), findsOneWidget);
  });
}
