import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/app_sheet.dart';

Future<void> _host(
  WidgetTester t,
  Future<Object?> Function(BuildContext) open,
  List<Object?> results,
) async {
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => results.add(await open(context)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

void main() {
  group('showAppConfirmSheet', () {
    Future<bool> open(BuildContext c, {bool danger = false}) =>
        showAppConfirmSheet(
          context: c,
          caption: 'Настройки',
          title: 'Удалить задачу?',
          message: 'Действие нельзя отменить.',
          confirmLabel: 'Удалить',
          danger: danger,
        );

    testWidgets('renders the app sheet header, message and buttons', (t) async {
      final results = <Object?>[];
      await _host(t, open, results);

      expect(find.byType(AppSheetFrame), findsOneWidget);
      expect(find.text('НАСТРОЙКИ'), findsOneWidget);
      expect(find.text('Удалить задачу?'), findsOneWidget);
      expect(find.text('Действие нельзя отменить.'), findsOneWidget);
      expect(find.text('Отмена'), findsOneWidget);
      expect(find.byTooltip('Закрыть'), findsOneWidget);
    });

    testWidgets('confirm returns true', (t) async {
      final results = <Object?>[];
      await _host(t, open, results);
      await t.tap(find.text('Удалить'));
      await t.pumpAndSettle();
      expect(results, [true]);
      expect(find.byType(AppSheetFrame), findsNothing);
    });

    testWidgets('cancel, close and barrier return false', (t) async {
      final results = <Object?>[];
      await _host(t, open, results);
      await t.tap(find.text('Отмена'));
      await t.pumpAndSettle();

      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Закрыть'));
      await t.pumpAndSettle();

      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();

      expect(results, [false, false, false]);
    });

    testWidgets('danger paints the confirm button with the error color', (
      t,
    ) async {
      final results = <Object?>[];
      await _host(t, (c) => open(c, danger: true), results);
      final button = t.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Удалить'),
      );
      final context = t.element(find.text('Удалить'));
      expect(
        button.style?.backgroundColor?.resolve({}),
        Theme.of(context).colorScheme.error,
      );
    });
  });

  group('showAppTextPromptSheet', () {
    Future<String?> open(BuildContext c, {bool required = false}) =>
        showAppTextPromptSheet(
          context: c,
          caption: 'Расход',
          title: 'Причина отклонения',
          message: 'Автор увидит причину.',
          hint: 'Укажите причину',
          confirmLabel: 'Отклонить',
          required: required,
        );

    testWidgets('returns the trimmed text', (t) async {
      final results = <Object?>[];
      await _host(t, open, results);

      expect(find.text('РАСХОД'), findsOneWidget);
      expect(find.text('Автор увидит причину.'), findsOneWidget);
      await t.enterText(find.byType(TextField), '  нет чека  ');
      await t.tap(find.text('Отклонить'));
      await t.pumpAndSettle();
      expect(results, ['нет чека']);
    });

    testWidgets('optional prompts accept an empty comment', (t) async {
      final results = <Object?>[];
      await _host(t, open, results);
      await t.tap(find.text('Отклонить'));
      await t.pumpAndSettle();
      expect(results, ['']);
    });

    testWidgets('required prompts stay disabled until text is entered', (
      t,
    ) async {
      final results = <Object?>[];
      await _host(t, (c) => open(c, required: true), results);

      FilledButton button() =>
          t.widget(find.widgetWithText(FilledButton, 'Отклонить'));
      expect(button().onPressed, isNull);

      await t.enterText(find.byType(TextField), '   ');
      await t.pump();
      expect(button().onPressed, isNull);

      await t.enterText(find.byType(TextField), 'дубль');
      await t.pump();
      expect(button().onPressed, isNotNull);
      await t.tap(find.text('Отклонить'));
      await t.pumpAndSettle();
      expect(results, ['дубль']);
    });

    testWidgets('cancel returns null', (t) async {
      final results = <Object?>[];
      await _host(t, open, results);
      await t.tap(find.text('Отмена'));
      await t.pumpAndSettle();
      expect(results, [null]);
    });
  });
}
