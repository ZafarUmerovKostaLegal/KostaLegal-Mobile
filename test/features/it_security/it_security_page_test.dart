import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/it_security/domain/security_models.dart';
import 'package:kosta_legal/features/it_security/presentation/bloc/security_cubit.dart';
import 'package:kosta_legal/features/it_security/presentation/pages/it_security_page.dart';
import 'package:kosta_legal/features/it_security/presentation/security_ui.dart';

import '../../support/fake_file_device.dart';
import 'security_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeSecurity repository;
  late FakeReports reports;
  late FakeUserStore store;
  late FakeFileDevice device;

  setUp(() {
    repository = FakeSecurity();
    reports = FakeReports();
    store = FakeUserStore();
    device = FakeFileDevice();
  });

  Future<void> open(
    WidgetTester tester, {
    String? tab,
    Size size = const Size(360, 780),
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.light,
        home: BlocProvider(
          create: (_) =>
              SecurityCubit(repository: repository, userStore: store)..load(),
          child: ItSecurityPage(
            env: SecurityEnv(
              repository: repository,
              reports: reports,
              device: device,
              now: () => today,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (tab != null) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
    }
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    group('${platform.name}:', () {
      testWidgets('the newest day is open, others open on tap', (tester) async {
        await open(tester);
        expect(find.text('Сегодня, 26 октября'), findsOneWidget);
        expect(find.text('договор.txt'), findsNWidgets(2));
        expect(find.text('отчёт.pdf'), findsNothing);
        await tap(tester, find.text('Вчера, 25 октября'));
        expect(find.text('отчёт.pdf'), findsOneWidget);
        await tap(tester, find.text('Сегодня, 26 октября'));
        expect(find.text('договор.txt'), findsNothing);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('status, search and empty result', (tester) async {
        await open(tester);
        await tester.drag(find.text('Все · 5'), const Offset(-200, 0));
        await tester.pumpAndSettle();
        await tap(tester, find.text('Разрешено · 1'));
        expect(find.text('отчёт.pdf'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'ничего');
        await tester.pumpAndSettle();
        expect(find.text('По этим фильтрам ничего нет'), findsOneWidget);
      }, variant: variant);

      testWidgets('the filter picks a user and a channel', (tester) async {
        await open(tester);
        await tap(tester, find.byTooltip('Фильтр'));
        await tap(tester, find.text('Все пользователи'));
        await tap(tester, find.text('petr').last);
        await tap(tester, find.text('Все каналы'));
        await tap(tester, find.text('Браузер').last);
        await tap(tester, find.text('Показать'));
        expect(find.text('отчёт.pdf'), findsOneWidget);
        expect(find.text('Отчёт: petr'), findsOneWidget);
        expect(store.value, petr.id);
        await tap(tester, find.byTooltip('Фильтр'));
        await tap(tester, find.text('Сбросить'));
        expect(find.text('Сегодня, 26 октября'), findsOneWidget);
        expect(store.value, isNull);
      }, variant: variant);

      testWidgets('an event shows its history and its copy', (tester) async {
        await open(tester);
        await tap(tester, find.text('Есть копия'));
        expect(find.text('История · 3'), findsOneWidget);
        expect(find.text('Куда пытались отправить'), findsOneWidget);
        await tap(tester, find.text('Просмотр'));
        expect(repository.calls.last, 'file e1');
        expect(find.text('Текст договора'), findsOneWidget);
        await tester.tap(find.byTooltip('Скачать'));
        await tester.pumpAndSettle();
        expect(device.saved, ['договор.txt']);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('files and people', (tester) async {
        await open(tester, tab: 'Файлы');
        expect(find.text('Блокировок: 2'), findsOneWidget);
        await tap(tester, find.text('Люди'));
        expect(find.textContaining('лимит 20 МБ'), findsOneWidget);
        await tap(tester, find.text('ivan'));
        expect(find.text('Отчёт: ivan'), findsOneWidget);
        await tap(tester, find.text('Отчёт: ivan'));
        expect(find.text('Блокировки по дням'), findsOneWidget);
        await tap(tester, find.text('Скачать PDF'));
        expect(reports.reports.single.fileName, contains('ivan'));
        expect(device.saved.single, endsWith('.pdf'));
      }, variant: variant);

      testWidgets('a failed report is explained', (tester) async {
        reports.broken = true;
        await open(tester);
        await tap(tester, find.byTooltip('Ещё'));
        await tap(tester, find.text('Скачать отчёт'));
        expect(find.text('Не удалось подготовить отчёт'), findsOneWidget);
      }, variant: variant);

      testWidgets('limits: check, warn and save', (tester) async {
        await open(tester);
        await tap(tester, find.byTooltip('Ещё'));
        expect(find.text('Общий лимит: 100 МБ в день'), findsOneWidget);
        await tap(tester, find.text('Лимиты отправки'));
        final shared = find.byType(TextField).last;
        await tester.enterText(shared, '999999');
        await tap(tester, find.text('Сохранить'));
        expect(find.textContaining('Введите целое число'), findsOneWidget);
        await tester.enterText(shared, '');
        await tap(tester, find.text('Сохранить'));
        expect(find.text('Убрать общий лимит?'), findsOneWidget);
        await tap(tester, find.text('Отмена'));
        expect(repository.saved, isEmpty);
        await tester.enterText(shared, '70');
        await tap(tester, find.text('Сохранить'));
        expect(repository.saved.single, const GuardLimit(megabytes: 70));
        expect(find.text('Сохранено'), findsOneWidget);
        await tap(tester, find.text('Выберите пользователя'));
        await tap(tester, find.textContaining('PC-1 · 20 МБ'));
        expect(find.textContaining('Свой лимит: 20 МБ'), findsOneWidget);
        await tester.enterText(find.byType(TextField).last, '');
        await tap(tester, find.text('Сохранить').last);
        expect(repository.saved.last, GuardLimit.of(ivan, null));
        expect(find.textContaining('действует общий: 70'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('limits cannot be edited before they load', (tester) async {
        repository.broken.add('limits');
        await open(tester);
        await tap(tester, find.byTooltip('Ещё'));
        await tap(tester, find.text('Лимиты отправки'));
        expect(find.text('Сбой: limits'), findsOneWidget);
        expect(find.text('Сохранить'), findsNothing);
        repository.broken.clear();
        await tap(tester, find.text('Повторить'));
        expect(find.text('Сохранить'), findsOneWidget);
      }, variant: variant);

      testWidgets('storage: open, delete one, delete a month', (tester) async {
        await open(tester, tab: 'Хранилище');
        expect(find.textContaining('3 КБ'), findsWidgets);
        expect(find.text('старый.pdf'), findsNothing);
        await tap(tester, find.byTooltip('Действия: договор.txt'));
        await tap(tester, find.text('Удалить с диска'));
        expect(find.textContaining('в журнале 3 раза,'), findsOneWidget);
        await tap(tester, find.text('Отмена'));
        expect(repository.files, hasLength(2));
        await tap(tester, find.byTooltip('Удалить файлы: Сентябрь 2026'));
        await tap(tester, find.text('Удалить').last);
        expect(repository.files, [storedCopies.first]);
        expect(find.text('Файл удалён'), findsOneWidget);
        await tap(tester, find.text('договор.txt'));
        expect(find.text('Текст договора'), findsOneWidget);
      }, variant: variant);

      testWidgets('refreshes by itself only while it is on screen', (
        tester,
      ) async {
        await open(tester);
        int loads() =>
            repository.calls.where((call) => call == 'events').length;
        expect(loads(), 1);
        await tester.pump(const Duration(seconds: 21));
        expect(loads(), 2);
        await tap(tester, find.text('Есть копия'));
        await tester.pump(const Duration(seconds: 21));
        expect(loads(), 2);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 60));
        expect(loads(), 2);
      }, variant: variant);

      testWidgets('a failed journal offers a retry', (tester) async {
        repository.broken.add('events');
        await open(tester);
        expect(find.text('Сбой: events'), findsOneWidget);
        expect(find.text('Событий пока нет'), findsNothing);
        repository.broken.clear();
        await tap(tester, find.text('Повторить'));
        expect(find.text('Сегодня, 26 октября'), findsOneWidget);
      }, variant: variant);

      testWidgets('fits narrow screens with large text and wide ones', (
        tester,
      ) async {
        for (final (size, scale) in [
          (const Size(320, 640), 1.4),
          (const Size(1100, 800), 1.0),
        ]) {
          store.value = ivan.id;
          await open(tester, size: size, scale: scale);
          for (final tab in ['Файлы', 'Люди', 'Хранилище', 'События']) {
            await tester.tap(find.text(tab).last);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '$size $tab');
          }
          await tap(tester, find.text('Отчёт: ivan'));
          expect(tester.takeException(), isNull);
          await tap(tester, find.text('Закрыть'));
          await tap(tester, find.byTooltip('Ещё'));
          await tap(tester, find.text('Лимиты отправки'));
          expect(tester.takeException(), isNull);
          await tap(tester, find.text('Закрыть'));
          await tap(tester, find.text('Есть копия'));
          expect(find.text('Просмотр'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      }, variant: variant);
    });
  }
}
