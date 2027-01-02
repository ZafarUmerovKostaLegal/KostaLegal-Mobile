import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/i18n/app_strings.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_event.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';
import 'package:kosta_legal/features/auth/presentation/pages/login_page.dart';

class _Auth extends Cubit<AuthState> implements AuthBloc {
  _Auth([super.state = const AuthUnauthenticated()]);

  final events = <AuthEvent>[];

  @override
  void add(AuthEvent event) => events.add(event);

  void show(AuthState state) => emit(state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<_Auth> _pump(
  WidgetTester tester, {
  ThemeData? theme,
  AuthState state = const AuthUnauthenticated(),
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final auth = _Auth(state);
  addTearDown(auth.close);
  await tester.pumpWidget(
    BlocProvider<AuthBloc>.value(
      value: auth,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme ?? AppTheme.light,
        home: const LoginPage(),
      ),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
  return auth;
}

void main() {
  testWidgets('кнопка запускает вход', (tester) async {
    final auth = await _pump(tester);
    await tester.tap(find.text('Войти через Microsoft'));
    expect(auth.events, contains(const AuthLoginRequested()));
  });

  testWidgets('экран входа строится в тёмной теме', (tester) async {
    await _pump(tester, theme: AppTheme.dark);
    expect(find.text('Вход в портал'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ошибка входа видна в сообщении', (tester) async {
    final auth = await _pump(tester);
    auth.show(const AuthFailureState('Нет доступа'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Нет доступа'), findsOneWidget);
  });

  testWidgets('причина выхода видна сразу, сессию можно восстановить', (
    tester,
  ) async {
    final auth = await _pump(
      tester,
      state: const AuthUnauthenticated(
        message: 'Нет подключения к сети',
        canRestore: true,
      ),
    );
    expect(find.text('Нет подключения к сети'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Повторить'));
    expect(auth.events, contains(const AuthCheckRequested()));
  });

  testWidgets('истёкшая сессия объясняется без кнопки повтора', (tester) async {
    await _pump(
      tester,
      state: const AuthUnauthenticated(message: 'Сессия истекла'),
    );
    expect(find.text('Сессия истекла'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
  });

  testWidgets('ссылка IT-службы показывает адрес без почтовой программы', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (_) async => false,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        null,
      ),
    );
    await _pump(tester);
    await tester.tap(find.text('Обратитесь в IT-службу'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining(AppStrings.supportEmail), findsOneWidget);
  });
}
