import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/utils/vacation_logic.dart';
import 'package:kosta_legal/features/vacation/presentation/widgets/partner_picker_sheet.dart';

const _olga = VacationPartner(userId: 1, name: 'Olga', position: 'Partner');
const _ivan = VacationPartner(userId: 2, name: 'Ivan', email: 'ivan@test.uz');
const _head = VacationPartner(
  userId: 3,
  name: 'Head',
  email: vacationManagingPartnerEmail,
  position: 'Partner',
);

void main() {
  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  late List<VacationPartner?> picked;

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    ThemeData? theme,
  }) async {
    picked = [];
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => picked.add(
              await showPartnerPicker(
                context,
                partners: const [_olga, _ivan, _head],
                selected: _ivan,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('the managing partner comes first and roles are shown', (
    tester,
  ) async {
    await open(tester);
    expect(
      tester.getTopLeft(find.text('Head')).dy,
      lessThan(tester.getTopLeft(find.text('Olga')).dy),
    );
    expect(find.text('Управляющий партнёр'), findsOneWidget);
    expect(find.text('Партнёр'), findsOneWidget);
    expect(find.text('ivan@test.uz'), findsOneWidget);
  }, variant: platforms);

  testWidgets('search works in the wrong layout and returns a choice', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'щдпф');
    await tester.pumpAndSettle();
    expect(find.text('Ivan'), findsNothing);
    expect(find.text('Утверждает сразу'), findsNothing);
    await tester.tap(find.text('Olga'));
    await tester.pumpAndSettle();
    expect(picked, [_olga]);
  }, variant: platforms);

  testWidgets('shows an empty result and closes without a choice', (
    tester,
  ) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Никого не нашли'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(picked, [null]);
  }, variant: platforms);

  testWidgets('the sheet does not blur what is behind it', (tester) async {
    await open(tester);
    expect(find.byType(BackdropFilter), findsNothing);
  }, variant: platforms);

  testWidgets('fits a narrow dark screen with large text', (tester) async {
    await open(
      tester,
      size: const Size(320, 640),
      scale: 2,
      theme: AppTheme.dark,
    );
    expect(tester.takeException(), isNull);
  }, variant: platforms);
}
