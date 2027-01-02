import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/adaptive_controls.dart';
import 'package:kosta_legal/core/widgets/app_controls.dart';
import 'package:kosta_legal/core/widgets/app_toolbar_scaffold.dart';

void main() {
  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    double scale = 1,
    ThemeData? theme,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a standalone search field draws its own pill', (tester) async {
    final queries = <String>[];
    final submitted = <String>[];
    await pump(
      tester,
      Column(
        children: [
          AppSearchField(
            hint: 'Поиск',
            onChanged: queries.add,
            onSubmitted: submitted.add,
          ),
        ],
      ),
    );
    expect(find.byType(AppSearchSurface), findsOneWidget);
    expect(tester.getSize(find.byType(AppSearchSurface)), const Size(358, 56));
    await tester.enterText(find.byType(TextField), 'анна');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(submitted, ['анна']);
    await tester.tap(find.byTooltip('Очистить'));
    expect(queries, ['анна', '']);
  }, variant: platforms);

  testWidgets('a toolbar row keeps its buttons inside one pill', (
    tester,
  ) async {
    var filters = 0;
    await pump(
      tester,
      Column(
        children: [
          AppToolbarRow(
            search: AppSearchField(hint: 'Поиск', onChanged: (_) {}),
            actions: [
              AppDropButton(label: 'Раздел', tooltip: 'Раздел', onTap: () {}),
              AppToolButton(
                icon: Icons.tune_rounded,
                tooltip: 'Фильтры',
                onPressed: () => filters++,
              ),
            ],
          ),
        ],
      ),
    );
    final pill = find.byType(AppSearchSurface);
    expect(pill, findsOneWidget);
    final bounds = tester.getRect(pill);
    for (final tooltip in ['Раздел', 'Фильтры']) {
      final button = tester.getRect(find.byTooltip(tooltip));
      expect(bounds.contains(button.topLeft), isTrue);
      expect(bounds.contains(button.bottomRight), isTrue);
    }
    await tester.tap(find.byTooltip('Фильтры'));
    expect(filters, 1);
  }, variant: platforms);

  testWidgets('a dense field fits a compact toolbar', (tester) async {
    await pump(
      tester,
      Column(
        children: [AppSearchField(hint: 'П', dense: true, onChanged: (_) {})],
      ),
    );
    expect(tester.getSize(find.byType(AppSearchSurface)).height, 44);
  }, variant: platforms);

  testWidgets('grows with large text in the dark theme', (tester) async {
    await pump(
      tester,
      Column(
        children: [
          AppSearchField(hint: 'Очень длинная подсказка', onChanged: (_) {}),
        ],
      ),
      scale: 2,
      theme: AppTheme.dark,
    );
    expect(tester.takeException(), isNull);
  }, variant: platforms);

  testWidgets('segments fill the width even in a centered column', (
    tester,
  ) async {
    var selected = 0;
    await pump(
      tester,
      Column(
        children: [
          AppSegmentedControl<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Проекты')),
              ButtonSegment(value: 1, label: Text('Команды')),
              ButtonSegment(value: 2, label: Text('Люди')),
            ],
            selected: const {0},
            onSelectionChanged: (value) => selected = value.first,
          ),
        ],
      ),
    );
    expect(tester.getSize(find.byType(AppSegmentedControl<int>)).width, 358);
    await tester.tapAt(tester.getCenter(find.text('Люди')));
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(
      tester.getCenter(find.text('Люди')).dx -
          tester.getCenter(find.text('Команды')).dx,
      closeTo(358 / 3, 4),
    );
  }, variant: platforms);
}
