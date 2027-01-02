import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/shell/keyboard_space.dart';

const _screen = Size(400, 800);
const _keyboard = 300.0;
final _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

void main() {
  void openKeyboard(WidgetTester tester) {
    tester.view
      ..physicalSize = _screen
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding()
      ..viewPadding = const FakeViewPadding(bottom: 34)
      ..viewInsets = const FakeViewPadding(bottom: _keyboard);
    addTearDown(tester.view.reset);
  }

  testWidgets('фон страницы доходит до низа экрана под клавиатурой', (
    tester,
  ) async {
    openKeyboard(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: KeyboardUnderlayScaffold(
          body: Scaffold(
            key: Key('page'),
            backgroundColor: Colors.black,
            body: SizedBox.expand(key: Key('content')),
          ),
        ),
      ),
    );
    expect(
      tester.getRect(find.byKey(const Key('page'))),
      Offset.zero & _screen,
    );
    expect(
      tester.getRect(find.byKey(const Key('content'))).bottom,
      _screen.height - _keyboard,
    );
  }, variant: _platforms);

  testWidgets('страница без своего отступа встаёт над клавиатурой один раз', (
    tester,
  ) async {
    openKeyboard(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: KeyboardUnderlayScaffold(
          body: KeyboardSpace(
            child: KeyboardSpace(
              child: Scaffold(body: SizedBox.expand(key: Key('content'))),
            ),
          ),
        ),
      ),
    );
    final content = find.byKey(const Key('content'));
    expect(tester.getRect(content).bottom, _screen.height - _keyboard);
    expect(MediaQuery.viewInsetsOf(tester.element(content)).bottom, 0);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(tester.getRect(content).bottom, _screen.height);
  }, variant: _platforms);

  testWidgets('уведомление показывается над клавиатурой', (tester) async {
    openKeyboard(tester);
    await tester.pumpWidget(
      const MaterialApp(
        home: KeyboardUnderlayScaffold(
          body: Scaffold(body: SizedBox.expand(key: Key('content'))),
        ),
      ),
    );
    ScaffoldMessenger.of(
      tester.element(find.byKey(const Key('content'))),
    ).showSnackBar(const SnackBar(content: Text('Сохранено')));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text('Сохранено')).bottom,
      lessThan(_screen.height - _keyboard),
    );
  }, variant: _platforms);
}
