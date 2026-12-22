import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/home/presentation/widgets/home_hub_greeting.dart';

const _user = User(
  id: 1,
  email: 'zafar@example.test',
  displayName: 'Zafar Karimov',
  role: 'Сотрудник',
);

final _wednesday = DateTime(2026, 12, 16, 13, 4);

Widget _wrap({
  required Locale locale,
  User? user = _user,
  bool loading = false,
  DateTime? now,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    locale: locale,
    supportedLocales: const [Locale('ru'), Locale('en')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: HomeHubGreeting(
          user: user,
          loading: loading,
          now: now ?? _wednesday,
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('en');
  });

  testWidgets('renders uppercase date/time above greeting in Russian', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(locale: const Locale('ru')));
    await tester.pump();

    final meta = find.text('СРЕДА, 16 ДЕКАБРЯ · 13:04');
    final title = find.text('Доброго дня, Zafar');

    expect(meta, findsOneWidget);
    expect(title, findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HomeHubGreeting),
        matching: find.byType(Text),
      ),
      findsNWidgets(2),
    );
    expect(tester.getTopLeft(meta).dy, lessThan(tester.getTopLeft(title).dy));
  });

  testWidgets('renders uppercase date/time above greeting in English', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(locale: const Locale('en')));
    await tester.pump();

    expect(find.text('WEDNESDAY, DECEMBER 16 · 13:04'), findsOneWidget);
    expect(find.text('Good afternoon, Zafar'), findsOneWidget);
  });

  testWidgets('shows loading label while user is loading', (tester) async {
    await tester.pumpWidget(
      _wrap(locale: const Locale('ru'), user: null, loading: true),
    );
    await tester.pump();

    expect(find.text('СРЕДА, 16 ДЕКАБРЯ · 13:04'), findsOneWidget);
    expect(find.text('Доброго дня, Zafar'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(HomeHubGreeting),
        matching: find.byType(Text),
      ),
      findsNWidgets(2),
    );
  });
}
