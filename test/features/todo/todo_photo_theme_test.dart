import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/todo/domain/todo_photo_theme.dart';

import 'todo_test_support.dart';

List<int> _pixels(Map<Color, int> parts) => [
  for (final MapEntry(key: color, value: count) in parts.entries)
    for (var i = 0; i < count; i++) ...[
      (color.r * 255).round(),
      (color.g * 255).round(),
      (color.b * 255).round(),
      (color.a * 255).round(),
    ],
];

Future<Uint8List> _photo(Color fill, Color spot) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawRect(const Rect.fromLTWH(0, 0, 112, 112), Paint()..color = fill)
    ..drawRect(const Rect.fromLTWH(0, 0, 30, 30), Paint()..color = spot);
  final image = await recorder.endRecording().toImage(112, 112);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

ColorScheme _scheme(WidgetTester tester) => Theme.of(
  tester.element(find.byKey(const ValueKey('todo-board'))),
).colorScheme;

Future<void> _settlePhoto(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  test('the average brightness of the photo picks a dark or light scheme', () {
    final dark = deriveTodoPhotoPalette(_pixels({const Color(0xFF3B2A20): 50}));
    expect(dark.dark, isTrue);
    expect(dark.text, 0xFFF1F5F9);
    final light = deriveTodoPhotoPalette(
      _pixels({const Color(0xFFE8F0F5): 50}),
    );
    expect(light.dark, isFalse);
    expect(light.surface, 0xFFFFFFFF);
    expect(light.text, 0xFF0F172A);
  });

  test('dark surfaces keep the hue of the photo', () {
    final palette = deriveTodoPhotoPalette(
      _pixels({const Color(0xFF5A2A10): 50}),
    );
    final hue = HSLColor.fromColor(Color(palette.surface)).hue;
    expect(hue, closeTo(21, 6));
  });

  test('the accent comes from the most vivid pixels', () {
    final palette = deriveTodoPhotoPalette(
      _pixels({
        const Color(0xFF303030): 90,
        const Color(0xFF22C55E): 10,
        const Color(0x40FF0000): 50,
      }),
    );
    final hue = HSLColor.fromColor(Color(palette.accent)).hue;
    expect(hue, closeTo(142, 4));
  });

  test('text, accent and buttons stay readable on any photo', () {
    for (var hue = 0; hue < 360; hue += 30) {
      for (final lightness in const [0.05, 0.2, 0.4, 0.6, 0.8, 0.97]) {
        final color = HSLColor.fromAHSL(
          1,
          hue.toDouble(),
          0.9,
          lightness,
        ).toColor();
        final p = deriveTodoPhotoPalette(_pixels({color: 20}));
        for (final background in [p.surface, p.column]) {
          for (final front in [p.text, p.muted, p.accent]) {
            expect(
              todoContrast(front, background),
              greaterThanOrEqualTo(4.5),
              reason: '$hue $lightness',
            );
          }
        }
        expect(todoContrast(p.accent, p.onAccent), greaterThan(4.4));
      }
    }
  });

  test('a photo without usable pixels gives a light scheme', () {
    expect(deriveTodoPhotoPalette(const []).dark, isFalse);
  });

  testWidgets('a dark photo darkens the board, cards and sheets', (
    tester,
  ) async {
    final repository = FakeTodoRepository(
      board: sampleBoard(background: '/api/v1/media/a.png'),
    );
    repository.image = await tester.runAsync(
      () => _photo(const Color(0xFF2A211B), const Color(0xFFE08A3C)),
    );
    await pumpTodo(tester, repository);
    await _settlePhoto(tester);
    expect(_scheme(tester).brightness, Brightness.dark);
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.light);

    await tester.tap(find.byTooltip('Дополнительно'));
    await tester.pumpAndSettle();
    final sheet = Theme.of(tester.element(find.text('Экспорт данных')));
    expect(sheet.colorScheme.primary, _scheme(tester).primary);

    await tester.tap(find.text('Убрать фон'));
    await tester.pumpAndSettle();
    expect(_scheme(tester).brightness, Brightness.light);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a light photo lightens the board in the dark theme', (
    tester,
  ) async {
    final repository = FakeTodoRepository(
      board: sampleBoard(background: '/api/v1/media/a.png'),
    );
    repository.image = await tester.runAsync(
      () => _photo(const Color(0xFFE9F1F6), const Color(0xFF1E88C8)),
    );
    await pumpTodo(tester, repository, brightness: Brightness.dark);
    await _settlePhoto(tester);
    expect(_scheme(tester).brightness, Brightness.light);
  });

  testWidgets('a broken photo keeps the theme of the app', (tester) async {
    final repository = FakeTodoRepository(
      board: sampleBoard(background: '/api/v1/media/a.png'),
    )..image = Uint8List.fromList([1, 2, 3]);
    await pumpTodo(tester, repository, brightness: Brightness.dark);
    await _settlePhoto(tester);
    expect(_scheme(tester).brightness, Brightness.dark);
    tester.takeException();
  });
}
