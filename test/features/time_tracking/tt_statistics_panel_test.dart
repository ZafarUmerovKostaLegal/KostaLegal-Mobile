import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_statistics.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_statistics_panel.dart';

import 'tt_statistics_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeStatistics repository;
  late FakeStatsProjects tracking;

  setUp(() {
    repository = FakeStatistics();
    tracking = FakeStatsProjects();
  });

  Future<void> open(
    WidgetTester tester, {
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
        home: Scaffold(
          body: TtStatisticsPanel(
            repository: repository,
            tracking: tracking,
            userId: 1,
            today: statsToday,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> chooseDeal(WidgetTester tester) async {
    await tap(tester, find.text('Выбрать проект'));
    await tap(tester, find.text('Сделка с активами'));
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    group('${platform.name}:', () {
      testWidgets('a project shows hours, money, chart and rows', (
        tester,
      ) async {
        await open(tester);
        await chooseDeal(tester);
        expect(find.text('12:30'), findsOneWidget);
        expect(find.text('1\u00A0500\u00A0USD'), findsOneWidget);
        expect(find.text('Получено за час'), findsOneWidget);
        await tap(tester, find.byKey(const ValueKey('bar-2')));
        expect(
          find.textContaining('8:30 ч, оплачиваемых 6:00'),
          findsOneWidget,
        );
        await tester.drag(
          find.byKey(const ValueKey('bar-2')),
          const Offset(-260, 0),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('4:00 ч, оплачиваемых 4:00'),
          findsOneWidget,
        );
        expect(find.textContaining('В среднем 6:15'), findsOneWidget);
        await scrollTo(tester, find.text('Показать ещё'));
        expect(find.text('Юрист 6'), findsNothing);
        await tap(tester, find.text('Показать ещё'));
        await scrollTo(tester, find.text('Юрист 7'));
        await scrollTo(tester, find.text('Мария Соколова'));
        expect(find.text('Drafting'), findsOneWidget);
        expect(find.textContaining('получено 800'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('a person never gets the whole project payment as theirs', (
        tester,
      ) async {
        await open(tester);
        await tap(tester, find.text('Люди'));
        await tap(tester, find.text('Выбрать сотрудника'));
        await tap(tester, find.text('Пётр Партнёр'));
        expect(find.text('Получено'), findsNothing);
        expect(find.text('Получено за час'), findsNothing);
        expect(find.textContaining('а не доля сотрудника'), findsOneWidget);
        await scrollTo(tester, find.text('Клиент Альфа'));
        await scrollTo(tester, find.textContaining('Альфа Групп'));
        expect(find.textContaining('получено'), findsNothing);
        expect(find.text('По сотрудникам'), findsNothing);
      }, variant: variant);

      testWidgets('a newer server gives a person their exact share', (
        tester,
      ) async {
        repository.answer = StatsReport(
          summary: const StatsSummary(
            hours: 10,
            billableHours: 10,
            money: [
              StatsMoney('USD', 1500, 160),
              StatsMoney('UZS', 3000000, 0),
            ],
          ),
          days: sampleStats.days,
          rows: const [mariaRow],
          total: 1,
        );
        await open(tester);
        await tap(tester, find.text('Люди'));
        await tap(tester, find.text('Выбрать сотрудника'));
        await tap(tester, find.text('Пётр Партнёр'));
        expect(find.text('Получено'), findsOneWidget);
        expect(find.text('160\u00A0USD'), findsOneWidget);
        expect(
          find.text('1\u00A0500\u00A0USD\n3\u00A0000\u00A0000\u00A0UZS'),
          findsOneWidget,
        );
        expect(find.text('доля в оплате проектов по часам'), findsOneWidget);
        await scrollTo(tester, find.textContaining('получено 800'));
      }, variant: variant);

      testWidgets('different currencies are shown apart', (tester) async {
        repository.answer = StatsReport(
          summary: const StatsSummary(
            hours: 12.5,
            amount: 3001500,
            packageFees: 100,
          ),
          days: sampleStats.days,
          rows: const [mariaRow, petrRow],
          total: 2,
        );
        await open(tester);
        await tap(tester, find.text('Команды'));
        await tap(tester, find.text('Выбрать команду'));
        await tap(tester, find.text('Команда Алишера'));
        expect(
          find.text('1\u00A0500\u00A0USD\n3\u00A0000\u00A0000\u00A0UZS'),
          findsOneWidget,
        );
        expect(find.textContaining('3\u00A0001\u00A0500'), findsNothing);
        expect(find.text('без абонентской платы по пакетам'), findsOneWidget);
      }, variant: variant);

      testWidgets('rows are searched and an incomplete list says so', (
        tester,
      ) async {
        repository.pages = (page) => StatsReport(
          summary: sampleStats.summary,
          rows: page == 1 ? const [mariaRow, petrRow] : const [],
          total: 900,
        );
        await open(tester);
        await chooseDeal(tester);
        await scrollTo(tester, find.byType(TextField));
        expect(
          find.textContaining('Показаны не все записи, а 2'),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextField), 'court');
        await tester.pumpAndSettle();
        expect(find.text('Мария Соколова'), findsNothing);
        expect(find.text('Пётр Партнёр'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'ничего');
        await tester.pumpAndSettle();
        expect(find.text('Ничего не нашли'), findsOneWidget);
      }, variant: variant);

      testWidgets('periods, empty reports and retries', (tester) async {
        await open(tester);
        await chooseDeal(tester);
        repository.answer = const StatsReport();
        await tap(tester, find.byTooltip('Предыдущий период'));
        expect(repository.calls.last, 'project p2 2026-11-01 2026-11-30 1');
        expect(find.text('Часов за период нет'), findsOneWidget);
        await tap(tester, find.text('Ноябрь 2026'));
        repository.reportFailure = 'Нет связи';
        await tap(tester, find.text('Квартал'));
        expect(find.text('Нет связи'), findsOneWidget);
        expect(find.text('Часов за период нет'), findsNothing);
        repository
          ..reportFailure = null
          ..answer = sampleStats;
        await tap(tester, find.text('Повторить'));
        expect(repository.calls.last, 'project p2 2026-10-01 2026-12-31 1');
        expect(find.text('12:30'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('explains an empty list', (tester) async {
        tracking.projects = const [];
        repository.people = const [];
        await open(tester);
        expect(find.textContaining('нет доступа ни к одному'), findsOneWidget);
        await tap(tester, find.text('Люди'));
        expect(find.text('Выбирать пока не из чего'), findsOneWidget);
      }, variant: variant);

      testWidgets('large text and a wide screen fit', (tester) async {
        for (final (size, scale) in const [
          (Size(320, 640), 1.6),
          (Size(1024, 768), 1.0),
        ]) {
          await open(tester, size: size, scale: scale);
          await chooseDeal(tester);
          await scrollTo(tester, find.text('Мария Соколова'));
          expect(tester.takeException(), isNull, reason: '$size');
        }
      }, variant: variant);
    });
  }
}
