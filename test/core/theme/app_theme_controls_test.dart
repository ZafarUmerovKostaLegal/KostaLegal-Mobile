import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/app_controls.dart';

void main() {
  final android = TargetPlatformVariant.only(TargetPlatform.android);

  testWidgets('buttons share one height and corner', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                FilledButton(onPressed: () {}, child: const Text('a')),
                OutlinedButton(onPressed: () {}, child: const Text('b')),
              ],
            ),
          ),
        ),
      );
      for (final type in [FilledButton, OutlinedButton]) {
        final material = find.descendant(
          of: find.byType(type),
          matching: find.byType(Material),
        );
        expect(tester.getSize(material).height, 44);
        expect(
          (tester.widget<Material>(material).shape! as RoundedRectangleBorder)
              .borderRadius,
          BorderRadius.circular(AppTheme.controlRadius),
        );
      }
    }
  }, variant: android);

  testWidgets('a plain field looks like the shared one', (tester) async {
    late InputDecoration shared;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            shared = appInputDecoration(context, '');
            return const SizedBox();
          },
        ),
      ),
    );
    final theme = AppTheme.light.inputDecorationTheme;
    expect(theme.enabledBorder, shared.enabledBorder);
    expect(theme.focusedBorder, shared.focusedBorder);
    expect(theme.errorBorder, shared.errorBorder);
    expect(theme.fillColor, shared.fillColor);
  }, variant: android);

  testWidgets('a disabled text field cannot be edited', (tester) async {
    final controller = TextEditingController(text: 'x');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppTextField(controller: controller, hint: '', enabled: false),
        ),
      ),
    );
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
  });

  test('messages float on every platform', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(AppTheme.light.snackBarTheme.behavior, SnackBarBehavior.floating);
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
