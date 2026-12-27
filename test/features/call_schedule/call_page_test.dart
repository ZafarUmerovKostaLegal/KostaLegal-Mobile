import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/call_schedule/presentation/bloc/call_schedule_cubit.dart';
import 'package:kosta_legal/features/call_schedule/presentation/pages/call_schedule_page.dart';

import 'call_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeCallRepository repository;
  late FakeCallDevice device;

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 780)}) {
    repository = FakeCallRepository();
    device = FakeCallDevice();
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return tester
        .pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: BlocProvider(
              create: (_) => CallScheduleCubit(
                repository: repository,
                now: () => callToday,
              ),
              child: CallSchedulePage(
                repository: repository,
                device: device,
                user: const User(
                  id: 7,
                  email: 'user@example.test',
                  displayName: 'U',
                  role: 'Сотрудник',
                ),
              ),
            ),
          ),
        )
        .then((_) => tester.pumpAndSettle());
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    testWidgets('a day shows its calls and a call opens its link', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Май 2026'), findsOneWidget);
      expect(find.text('Созвон с клиентом'), findsOneWidget);
      expect(find.text('Планёрка'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('call-day-2026-05-20')));
      await tester.pumpAndSettle();
      expect(find.text('Планёрка'), findsOneWidget);
      await tester.tap(find.byTooltip('Сегодня'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Созвон с клиентом'));
      await tester.tap(find.text('Созвон с клиентом'));
      await tester.pumpAndSettle();
      expect(find.text('10:00 · 1 ч 30 мин'), findsOneWidget);
      expect(find.text('Ссылка на встречу небезопасна'), findsOneWidget);
      await tester.ensureVisible(find.text('Открыть в Zoom'));
      await tester.tap(find.text('Открыть в Zoom'));
      await tester.pumpAndSettle();
      expect(device.opened.single, Uri.parse('https://zoom.us/j/1'));
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('months are switched and the calendar is chosen', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byTooltip('Следующий месяц'));
      await tester.pumpAndSettle();
      expect(find.text('Июнь 2026'), findsOneWidget);
      expect(find.text('Звонков нет'), findsOneWidget);

      await tester.tap(find.byTooltip('Выбрать календарь'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Birthdays'));
      await tester.pumpAndSettle();
      expect(repository.calls.last, 'events 2026-06-01 2026-07-01 b');
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a call is created', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Новый звонок'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Создать'));
      await tester.pumpAndSettle();
      expect(find.text('Укажите тему'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('call-subject')),
        'Переговоры',
      );
      await tester.tap(find.text('Создать'));
      await tester.pumpAndSettle();
      final (draft, calendar) = repository.created.single;
      expect(draft.start, DateTime(2026, 5, 14, 10));
      expect(draft.end, DateTime(2026, 5, 14, 10, 30));
      expect(calendar, 'k');
      expect(find.text('Звонок создан'), findsOneWidget);
      expect(find.text('Переговоры'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('files of the day are added, saved and deleted', (
      tester,
    ) async {
      await open(tester);
      await tester.ensureVisible(find.byTooltip('Файлы дня'));
      await tester.tap(find.byTooltip('Файлы дня'));
      await tester.pumpAndSettle();
      expect(find.text('agenda.pdf'), findsOneWidget);
      expect(find.byTooltip('Удалить'), findsOneWidget);

      await tester.tap(find.text('Добавить файл'));
      await tester.pumpAndSettle();
      expect(find.text('notes.txt'), findsOneWidget);
      await tester.tap(find.byTooltip('Скачать').first);
      await tester.pumpAndSettle();
      expect(device.saved, ['notes.txt']);

      await tester.tap(find.byTooltip('Удалить').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      expect(repository.calls.last, 'delete new');
      expect(find.text('notes.txt'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: variant);
  }

  testWidgets('a narrow phone and a tablet have no overflow', (tester) async {
    await open(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    await open(tester, size: const Size(1024, 768));
    expect(tester.takeException(), isNull);
  });
}
