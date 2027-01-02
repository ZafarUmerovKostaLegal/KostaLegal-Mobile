import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/app/error_guard.dart';

void main() {
  test(
    'a failed startup step is reported and does not stop the launch',
    () async {
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      addTearDown(() => FlutterError.onError = previous);
      await guardStartupStep('шаг', () async => throw StateError('boom'));
      expect(reported.single.exception, isA<StateError>());
    },
  );

  testWidgets('the startup failure screen retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(StartupFailureApp(onRetry: () async => retries++));
    expect(find.text('Не удалось запустить приложение'), findsOneWidget);
    await tester.tap(find.text('Повторить'));
    await tester.pump();
    expect(retries, 1);
    expect(find.text('Повторить'), findsOneWidget);
  });

  testWidgets('the broken widget notice builds without an app', (tester) async {
    await tester.pumpWidget(const BrokenWidgetNotice());
    expect(find.text('Не удалось показать этот раздел'), findsOneWidget);
  });
}
