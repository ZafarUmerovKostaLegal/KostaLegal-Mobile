import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/admin/domain/admin_logic.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/admin/presentation/bloc/admin_late_cubit.dart';
import 'package:kosta_legal/features/admin/presentation/bloc/admin_users_cubit.dart';
import 'package:kosta_legal/features/admin/presentation/bloc/user_card_cubit.dart';
import 'package:kosta_legal/features/admin/presentation/pages/admin_page.dart';
import 'package:kosta_legal/features/admin/presentation/pages/user_card_page.dart';

import 'admin_test_support.dart';

void main() {
  late FakeAdminRepository repository;
  late FakeAttendanceRepository attendance;
  late List<int> opened;

  setUpAll(() => initializeDateFormatting('ru'));

  setUp(() {
    repository = FakeAdminRepository();
    attendance = FakeAttendanceRepository();
    opened = [];
  });

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(430, 900),
    bool dark = false,
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: page,
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget admin({AdminAccess access = mainAdminAccess}) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => AdminUsersCubit(repository: repository, access: access),
      ),
      BlocProvider(
        create: (_) => AdminLateCubit(
          attendance: attendance,
          repository: repository,
          now: () => testNow,
        ),
      ),
    ],
    child: AdminPage(onOpenCard: (id) async => opened.add(id)),
  );

  Widget card({
    int id = 2,
    UserCardTab tab = UserCardTab.basic,
    AdminAccess access = mainAdminAccess,
  }) => BlocProvider(
    create: (_) => UserCardCubit(
      repository: repository,
      access: access,
      userId: id,
      now: () => testNow,
    ),
    child: UserCardPage(initialTab: tab),
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('сотрудники', () {
    testWidgets('сводка, карточки и метка «вы»', (tester) async {
      await pump(tester, admin());
      expect(find.text('Анна Главная (вы)'), findsOneWidget);
      expect(find.text('Активны'), findsOneWidget);
      expect(find.text('Время: сотрудник'), findsOneWidget);
      expect(find.text('Архип Старый'), findsNothing);
    });

    testWidgets('смена роли проходит через подтверждение', (tester) async {
      await pump(tester, admin());
      await tap(tester, find.text('Мария Соколова'));
      await tap(tester, find.text('Роль'));
      await tap(tester, find.text('Офис менеджер'));
      expect(find.text('Смена роли'), findsOneWidget);
      expect(repository.calls, isNot(contains('role 2 Офис менеджер')));
      await tap(tester, find.text('Сменить'));
      expect(repository.calls, contains('role 2 Офис менеджер'));
      expect(find.text('Офис менеджер'), findsWidgets);
    });

    testWidgets('роль во времени без должности не предлагается к сохранению', (
      tester,
    ) async {
      await pump(tester, admin());
      await tap(tester, find.text('Олег Новиков'));
      await tap(tester, find.text('Учёт времени'));
      await tap(tester, find.text('Менеджер'));
      expect(find.textContaining('Сначала укажите должность'), findsOneWidget);
      expect(repository.calls.where((c) => c.startsWith('tt ')), isEmpty);
    });

    testWidgets('должность выбирается из списка с поиском', (tester) async {
      await pump(tester, admin());
      await tap(tester, find.text('Олег Новиков'));
      await tap(tester, find.text('Должность'));
      await tester.enterText(find.byType(TextField).last, 'couns');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Counsel'));
      expect(repository.calls, contains('position 4 Counsel'));
      expect(find.text('Counsel'), findsWidgets);
    });

    testWidgets('блокировка, архив и закрытие листа', (tester) async {
      await pump(tester, admin());
      await tap(tester, find.text('Мария Соколова'));
      await tap(tester, find.text('Заблокировать'));
      await tap(tester, find.text('Заблокировать').last);
      expect(repository.calls, contains('block 2 true'));
      expect(find.text('Разблокировать'), findsOneWidget);
      await tap(tester, find.text('В архив'));
      await tap(tester, find.text('В архив').last);
      expect(repository.calls, contains('archive 2 true'));
      expect(find.text('Разблокировать'), findsNothing);
      expect(find.text('Мария Соколова'), findsNothing);
    });

    testWidgets('ошибка сервера видна в листе', (tester) async {
      repository.failures['block'] = const ServerException('Сервис отказал');
      await pump(tester, admin());
      await tap(tester, find.text('Сергей Блинов'));
      await tap(tester, find.text('Разблокировать'));
      expect(find.text('Сервис отказал'), findsOneWidget);
    });

    testWidgets('главный администратор закрыт для партнёра', (tester) async {
      await pump(tester, admin(access: partnerAccess));
      await tap(tester, find.text('Анна Главная'));
      expect(find.textContaining('только он сам'), findsOneWidget);
      await tester.tap(find.text('Роль'));
      await tester.pumpAndSettle();
      expect(find.text('Роль в системе'), findsNothing);
      await tap(tester, find.text('Карточка сотрудника'));
      expect(opened, [1]);
    });

    testWidgets('фильтр и пустой результат', (tester) async {
      await pump(tester, admin());
      await tap(tester, find.byTooltip('Фильтр'));
      await tap(tester, find.text('Показывать архивных'));
      await tap(tester, find.text('Показать'));
      await tester.scrollUntilVisible(
        find.text('Архип Старый'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('В архиве'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'никто');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Сотрудники не найдены'), findsOneWidget);
    });

    testWidgets('ошибка загрузки с повтором', (tester) async {
      repository.failures['users'] = const NetworkException('Нет сети');
      await pump(tester, admin());
      expect(find.textContaining('Не удалось загрузить'), findsOneWidget);
      repository.failures.clear();
      await tap(tester, find.text('Повторить'));
      expect(find.text('Пётр Партнёр'), findsOneWidget);
    });

    testWidgets('прокрутка догружает список', (tester) async {
      repository.all = [
        for (var i = 1; i <= 40; i++) AdminUser(id: i, name: 'Сотрудник $i'),
      ];
      await pump(tester, admin());
      await tester.scrollUntilVisible(
        find.text('Сотрудник 40'),
        600,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(repository.calls, contains(endsWith('24/24')));
    });
  });

  group('опоздания', () {
    testWidgets('список, объяснение и фото', (tester) async {
      await pump(tester, admin());
      await tap(tester, find.text('Опоздания'));
      expect(find.text('+1 ч 17 мин'), findsOneWidget);
      expect(find.text('Застряла в пробке на мосту'), findsOneWidget);
      await tap(tester, find.text('Открыть фото'));
      expect(find.text('Объяснительная'), findsOneWidget);
      expect(repository.calls.last, contains('/explanations/1.jpg'));
    });

    testWidgets('никто не опоздал', (tester) async {
      attendance.records = [punch('1', 'Анна', 8, 50)];
      await pump(tester, admin());
      await tap(tester, find.text('Опоздания'));
      expect(find.text('Опоздавших сегодня нет'), findsOneWidget);
    });
  });

  group('карточка', () {
    testWidgets('нагрузка и инициалы', (tester) async {
      await pump(tester, card());
      expect(find.text('40 ч в неделю'), findsOneWidget);
      await tap(tester, find.text('Нагрузка'));
      await tap(tester, find.text('30 часов'));
      expect(find.text('30 ч в неделю'), findsOneWidget);
      await tap(tester, find.text('Нагрузка'));
      await tap(tester, find.text('Своё значение'));
      await tester.enterText(find.byType(TextField), '200');
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Введите число от 1 до 168'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '32');
      await tap(tester, find.text('Сохранить'));
      expect(find.text('32 ч в неделю'), findsOneWidget);
      await tap(tester, find.text('Инициалы'));
      await tester.enterText(find.byType(TextField), 'mso');
      await tap(tester, find.text('Сохранить'));
      expect(repository.calls.last, 'initials 2 MSO');
      expect(find.text('MSO'), findsWidgets);
    });

    testWidgets('внештатный сотрудник уходит в архив', (tester) async {
      await pump(tester, card(id: manualUser.id));
      expect(find.text('Без входа в систему'), findsOneWidget);
      expect(find.text('Инициалы'), findsNothing);
      await tap(tester, find.text('В архив'));
      await tap(tester, find.text('В архив').last);
      expect(repository.calls.last, 'manual ${manualUser.id} true');
      expect(find.text('Вернуть из архива'), findsOneWidget);
    });

    testWidgets('не открылась — можно повторить', (tester) async {
      await pump(tester, card(id: 404));
      expect(find.text('Сотрудник не найден'), findsOneWidget);
      expect(find.text('Повторить'), findsOneWidget);
    });

    testWidgets('новая ставка завершает прежнюю', (tester) async {
      await pump(tester, card(tab: UserCardTab.rates));
      expect(find.text('120\u00A0USD'), findsOneWidget);
      expect(find.text('Альфа Групп · Сделка M&A'), findsOneWidget);
      await tap(tester, find.text('Добавить').first);
      await tap(tester, find.text('Добавить').last);
      expect(find.text('Введите сумму больше нуля'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('rate-amount')),
        '140,5',
      );
      await tap(tester, find.text('Всегда'));
      await tap(tester, find.text('20').last);
      await tap(tester, find.text('ОК'));
      expect(find.text('Завершить прежнюю ставку'), findsOneWidget);
      await tap(tester, find.text('Добавить').last);
      expect(repository.calls, contains('end r1 2026-12-19'));
      expect(
        repository.calls,
        contains('create billable 140.5 USD 2026-12-20..null null'),
      );
      expect(find.text('Ставка добавлена'), findsOneWidget);
    });

    testWidgets('смена с даты и удаление ставки', (tester) async {
      await pump(tester, card(tab: UserCardTab.rates));
      await tap(tester, find.text('120\u00A0USD'));
      await tap(tester, find.text('Сменить с даты'));
      await tap(tester, find.text('Сменить'));
      expect(find.textContaining('с какого дня'), findsOneWidget);
      await tap(tester, find.text('Выберите дату'));
      await tap(tester, find.text('20').last);
      await tap(tester, find.text('ОК'));
      await tester.enterText(
        find.byKey(const ValueKey('rate-change-amount')),
        '130',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('До 19.12.2026'), findsOneWidget);
      await tap(tester, find.text('Сменить'));
      expect(
        repository.calls,
        contains('change r1 billable 130 USD 2026-12-20..null null'),
      );
      await tap(tester, find.text('120\u00A0USD'));
      await tap(tester, find.text('Удалить'));
      await tap(tester, find.text('Удалить').last);
      expect(repository.calls, contains('delete r1'));
    });

    testWidgets('закрытая себестоимость и просмотр без прав', (tester) async {
      repository.cost = null;
      await pump(tester, card(tab: UserCardTab.rates, access: managerAccess));
      expect(find.textContaining('Себестоимость видят'), findsOneWidget);
      expect(find.text('Добавить'), findsNothing);
    });

    testWidgets('проекты: лента статусов прокручивается до краёв экрана', (
      tester,
    ) async {
      await pump(tester, card(tab: UserCardTab.projects));
      final strip = tester.getRect(
        find.ancestor(
          of: find.text('Архивные 1'),
          matching: find.byType(SingleChildScrollView),
        ),
      );
      final screen = tester.getRect(find.byType(Scaffold).first);
      expect(strip.left, screen.left);
      expect(strip.right, screen.right);
    });

    testWidgets('проекты: подключить, убрать, посмотреть часы', (tester) async {
      await pump(tester, card(tab: UserCardTab.projects));
      expect(find.text('Списано 13:45'), findsOneWidget);
      expect(find.text('Старый аудит'), findsNothing);
      await tap(tester, find.text('Архивные 1'));
      expect(find.text('Старый аудит'), findsOneWidget);
      await tap(tester, find.text('Активные 1'));
      await tap(tester, find.text('Сделка M&A'));
      expect(find.text('Проверка договора'), findsOneWidget);
      expect(find.text('1:30'), findsOneWidget);
      await tap(tester, find.text('Закрыть'));
      await tap(tester, find.byTooltip('Подключить к проекту'));
      await tap(tester, find.text('Лицензирование'));
      expect(repository.access, ['a1', 'z1', 'b1']);
      await tap(tester, find.byTooltip('Убрать из проекта').first);
      await tap(tester, find.text('Убрать'));
      expect(repository.access, ['z1', 'b1']);
    });

    testWidgets('проекты партнёра и общие действия', (tester) async {
      await pump(tester, card(tab: UserCardTab.projects));
      await tap(tester, find.byTooltip('Ещё'));
      await tap(tester, find.text('Подключить проекты партнёра'));
      await tap(tester, find.text('Пётр Партнёр'));
      expect(find.textContaining('добавлено проектов: 1 из 2'), findsOneWidget);
      await tap(tester, find.text('Подключить'));
      expect(repository.access, ['a1', 'z1', 'a2']);
      await tap(tester, find.byTooltip('Ещё'));
      await tap(tester, find.text('Перенос часов без доступа'));
      expect(repository.transfer, isTrue);
      await tap(tester, find.byTooltip('Ещё'));
      await tap(tester, find.text('Убрать из всех проектов'));
      await tap(tester, find.text('Убрать'));
      expect(repository.access, isEmpty);
      expect(find.text('Проектов пока нет'), findsOneWidget);
    });

    testWidgets('период часов', (tester) async {
      await pump(tester, card(tab: UserCardTab.projects));
      await tap(tester, find.byTooltip('Предыдущий период'));
      expect(find.text('Ноябрь 2026'), findsOneWidget);
      await tap(tester, find.text('Ноябрь 2026'));
      await tap(tester, find.text('Год'));
      expect(find.text('2026 год'), findsOneWidget);
    });
  });

  testWidgets('помещается при крупном тексте и повороте', (tester) async {
    for (final (size, dark) in const [
      (Size(360, 720), false),
      (Size(780, 360), true),
    ]) {
      for (final page in [
        admin(),
        for (final tab in UserCardTab.values) card(tab: tab),
      ]) {
        await pump(
          tester,
          KeyedSubtree(key: UniqueKey(), child: page),
          size: size,
          dark: dark,
          textScale: 1.6,
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
