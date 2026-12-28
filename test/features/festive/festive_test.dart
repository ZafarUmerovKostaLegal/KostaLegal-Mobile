import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/festive/data/festive_preference_store.dart';
import 'package:kosta_legal/features/festive/domain/festive_rules.dart';
import 'package:kosta_legal/features/festive/presentation/festive_controller.dart';
import 'package:kosta_legal/features/festive/presentation/widgets/garland.dart';
import 'package:kosta_legal/features/festive/presentation/widgets/santa_flight.dart';
import 'package:kosta_legal/features/festive/presentation/widgets/snow_bank.dart';
import 'package:kosta_legal/features/festive/presentation/widgets/snowfall_overlay.dart';
import 'package:kosta_legal/features/festive/presentation/widgets/tile_frost.dart';
import 'package:kosta_legal/features/festive/presentation/widgets/xmas_tree.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<FestivePreferenceStore> _prefs() async {
  SharedPreferences.setMockInitialValues({});
  return FestivePreferenceStore(await SharedPreferences.getInstance());
}

void main() {
  test('snow falls in winter for everyone and never without an account', () {
    final summer = DateTime(2026, 7, 1);
    final winter = DateTime(2026, 12, 1);
    expect(isFestiveUser('a@kostalegal.com', winter), isTrue);
    expect(isFestiveUser('a@kostalegal.com', DateTime(2027, 2, 28)), isTrue);
    expect(isFestiveUser('a@kostalegal.com', DateTime(2027, 3, 1)), isFalse);
    expect(isFestiveUser('a@kostalegal.com', summer), isFalse);
    expect(isFestiveUser('zumerov@kostalegal.com', summer), isTrue);
    expect(isFestiveUser(null, winter), isFalse);
  });

  test('the switch is remembered', () async {
    final store = await _prefs();
    final controller = FestiveController(
      store,
      now: () => DateTime(2026, 12, 28),
    );
    expect(controller.visible, isFalse);
    controller.bindUser('a@kostalegal.com');
    expect(controller.visible, isTrue);
    controller.setEnabled(false);
    expect(controller.visible, isFalse);
    expect(controller.available, isTrue);
    expect(store.enabled, isFalse);
    controller.dispose();
  });

  test('flakes stay on the screen and are fewer in calm mode', () {
    final scene = SnowScene(Random(3))..configure(const Size(400, 800));
    expect(scene.count, 28);
    for (var i = 0; i < 2000; i++) {
      scene.step(0.05);
    }
    scene.configure(const Size(1200, 800));
    expect(scene.count, 70);
    scene.configure(const Size(400, 800), calm: true);
    expect(scene.count, 14);
    scene.dispose();
  });

  testWidgets('decorations paint and the overlay follows the switch', (
    tester,
  ) async {
    final controller = FestiveController(
      await _prefs(),
      now: () => DateTime(2026, 12, 28),
    )..bindUser('a@kostalegal.com');
    addTearDown(controller.dispose);
    var opened = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Column(
                  children: [
                    const Garland(),
                    const SantaFlight(),
                    XmasTree(label: 'Ёлка', onOpen: () => opened++),
                    const SizedBox(
                      width: 170,
                      height: 108,
                      child: TileFrost(seed: 4, radius: 24, cap: true),
                    ),
                    const SnowBank(),
                  ],
                ),
                const SnowfallHost(),
              ],
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(SnowfallOverlay), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Ёлка'));
    expect(opened, 1);
    controller.setEnabled(false);
    await tester.pump();
    expect(find.byType(SnowfallOverlay), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
