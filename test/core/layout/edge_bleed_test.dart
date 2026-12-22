import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/layout/responsive_layout.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_report_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget strip) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              strip,
              const SizedBox(key: Key('next'), height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget strip(int count) => TtChipStrip(
    bleed: 12,
    children: [
      for (var i = 0; i < count; i++)
        SizedBox(key: ValueKey(i), width: 100, height: 40),
    ],
  );

  testWidgets('до прокрутки первый элемент стоит на отступе страницы', (
    tester,
  ) async {
    await pump(tester, strip(8));
    expect(tester.getTopLeft(find.byKey(const ValueKey(0))).dx, 12);
  });

  testWidgets('область прокрутки занимает всю ширину экрана', (tester) async {
    await pump(tester, strip(8));
    final area = tester.getRect(find.byType(SingleChildScrollView));
    expect(area.left, 0);
    expect(area.right, 400);
  });

  testWidgets('в конце прокрутки остаётся отступ справа', (tester) async {
    await pump(tester, strip(8));
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-2000, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopRight(find.byKey(const ValueKey(7))).dx, 388);
  });

  testWidgets('высота ленты берётся от содержимого', (tester) async {
    await pump(tester, strip(2));
    expect(tester.getSize(find.byType(EdgeBleed)).height, 40);
    expect(tester.getTopLeft(find.byKey(const Key('next'))).dy, 52);
  });

  testWidgets('элементы ленты нажимаются после прокрутки', (tester) async {
    final taps = <int>[];
    await pump(
      tester,
      TtChipStrip(
        bleed: 12,
        children: [
          for (var i = 0; i < 8; i++)
            TtPill(
              label: 'Раздел $i',
              selected: i == 0,
              onTap: () => taps.add(i),
            ),
        ],
      ),
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(-2000, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Раздел 7'));
    expect(taps, [7]);
  });
}
