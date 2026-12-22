import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';
import 'package:kosta_legal/features/contacts/presentation/bloc/contacts_cubit.dart';
import 'package:kosta_legal/features/contacts/presentation/bloc/internal_extensions_cubit.dart';
import 'package:kosta_legal/features/contacts/presentation/pages/contacts_page.dart';
import 'package:kosta_legal/features/contacts/presentation/pages/internal_communication_page.dart';
import 'package:kosta_legal/features/contacts/presentation/widgets/contact_tile.dart';

import 'contacts_test_support.dart';

void main() {
  late FakeContactsRepository repository;
  late List<String> copied;

  setUp(() {
    repository = FakeContactsRepository();
    copied = [];
  });

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(430, 900),
    bool dark = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: page,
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

  group('internal communication', () {
    Future<void> open(
      WidgetTester tester, {
      bool canManage = true,
      Size size = const Size(430, 900),
      bool dark = false,
    }) async {
      final cubit = InternalExtensionsCubit(
        repository: repository,
        canManage: canManage,
      );
      addTearDown(cubit.close);
      await pump(
        tester,
        BlocProvider.value(
          value: cubit,
          child: const InternalCommunicationPage(),
        ),
        size: size,
        dark: dark,
      );
    }

    testWidgets('lists people in the order of numbers', (tester) async {
      await open(tester, canManage: false);
      final tops = [
        for (final text in ['9', '12', '100'])
          tester.getTopLeft(find.text(text)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(find.text('Сотрудников: 3'), findsOneWidget);
      expect(find.byTooltip('Добавить контакт'), findsNothing);
      expect(find.byTooltip('Действия с контактом'), findsNothing);
    });

    testWidgets('copies a number by a tap', (tester) async {
      await open(tester, canManage: false);
      await tap(tester, find.text('Иван Петров'));
      expect(copied, ['12']);
      expect(find.text('Номер 12 скопирован'), findsOneWidget);
    });

    testWidgets('searches and clears the query', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'мария');
      await tester.pumpAndSettle();
      expect(find.text('Сотрудников: 1'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ничего');
      await tester.pumpAndSettle();
      expect(find.text('Никого не нашли'), findsOneWidget);
      await tap(tester, find.byTooltip('Очистить'));
      expect(find.text('Сотрудников: 3'), findsOneWidget);
    });

    testWidgets('adds, changes and deletes a contact', (tester) async {
      await open(tester);
      final name = find.byKey(const ValueKey('extension-name'));
      final number = find.byKey(const ValueKey('extension-number'));
      await tap(tester, find.byTooltip('Добавить контакт'));
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Укажите ФИО сотрудника'), findsOneWidget);
      await tester.enterText(name, 'Новый сотрудник');
      await tester.enterText(number, '205');
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Новый сотрудник'), findsOneWidget);
      expect(find.text('Сотрудников: 4'), findsOneWidget);

      await tap(tester, find.byTooltip('Действия с контактом').first);
      await tap(tester, find.text('Изменить'));
      await tester.enterText(number, '8');
      await tap(tester, find.text('Сохранить'));
      expect(repository.calls, contains('update 3 Мария Соколова 8'));

      await tap(tester, find.byTooltip('Действия с контактом').first);
      await tap(tester, find.text('Удалить'));
      await tap(tester, find.text('Удалить').last);
      expect(repository.calls, contains('delete 3'));
      expect(find.text('Мария Соколова'), findsNothing);
    });

    testWidgets('a refusal stays in the form', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Добавить контакт'));
      await tester.enterText(
        find.byKey(const ValueKey('extension-name')),
        'Дубль',
      );
      await tester.enterText(
        find.byKey(const ValueKey('extension-number')),
        '9',
      );
      repository.failure = const ServerException(
        'Такой внутренний номер уже есть',
      );
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Такой внутренний номер уже есть'), findsOneWidget);
      expect(find.text('Дубль'), findsOneWidget);
    });

    testWidgets('an error offers a retry', (tester) async {
      repository.failure = const ServerException('Сервис недоступен');
      await open(tester);
      expect(find.text('Сервис недоступен'), findsOneWidget);
      repository.failure = null;
      await tap(tester, find.text('Повторить'));
      expect(find.text('Рецепция'), findsOneWidget);
    });

    testWidgets('fits a narrow dark screen with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, size: const Size(320, 640), dark: true);
      await tap(tester, find.byTooltip('Добавить контакт'));
      expect(tester.takeException(), isNull);
    });
  });

  group('contacts', () {
    Future<FakeContactActions> open(
      WidgetTester tester, {
      bool canSeeClients = true,
      bool canManageClients = true,
      FakeContactActions? actions,
      Size size = const Size(430, 900),
    }) async {
      final used = actions ?? FakeContactActions();
      final cubit = ContactsCubit(
        repository: repository,
        access: ContactsAccess(
          userId: 7,
          canSeeClients: canSeeClients,
          canManageClients: canManageClients,
        ),
      );
      addTearDown(cubit.close);
      await pump(
        tester,
        BlocProvider.value(
          value: cubit,
          child: ContactsPage(actions: used),
        ),
        size: size,
      );
      return used;
    }

    testWidgets('shows colleagues and marks the current user', (tester) async {
      await open(tester);
      expect(find.text('Яна Петрова'), findsOneWidget);
      expect(find.text('Вы'), findsOneWidget);
      expect(find.byTooltip('Добавить контакт'), findsNothing);
      expect(repository.calls, ['colleagues']);
    });

    testWidgets('hides clients without access', (tester) async {
      await open(tester, canSeeClients: false);
      expect(find.byType(FloatingNavBar), findsNothing);
      expect(find.text('Клиенты'), findsNothing);
    });

    testWidgets('calls and writes from the list', (tester) async {
      final actions = await open(tester);
      await tap(tester, find.text('Клиенты'));
      expect(find.text('Alice Brown'), findsOneWidget);
      expect(find.textContaining('· основной'), findsOneWidget);
      expect(find.byTooltip('Позвонить'), findsOneWidget);
      await tap(tester, find.byTooltip('Позвонить'));
      await tap(tester, find.byTooltip('Написать').first);
      expect(actions.opened, ['tel:+998901234567', 'mailto:alice@beta.test']);
    });

    testWidgets('opens a card, copies and saves it to the phone', (
      tester,
    ) async {
      final actions = await open(tester);
      await tap(tester, find.text('Клиенты'));
      await tap(tester, find.text('Сергей Волков'));
      await tap(tester, find.byTooltip('Скопировать').first);
      expect(copied, ['+998 (90) 123-45-67']);
      expect(find.text('Телефон скопирован'), findsOneWidget);
      await tap(tester, find.text('Сохранить в телефон'));
      expect(actions.saved.single.name, 'Сергей Волков');
    });

    testWidgets('tells when the phone cannot help', (tester) async {
      await open(
        tester,
        actions: FakeContactActions(opens: false, saves: false),
      );
      await tap(tester, find.byTooltip('Написать').first);
      expect(find.text('Не нашли почтовое приложение'), findsOneWidget);
      await tap(tester, find.text('Яна Петрова'));
      await tap(tester, find.text('Сохранить в телефон'));
      expect(find.text('Не удалось открыть контакты телефона'), findsOneWidget);
    });

    testWidgets('adds a client contact', (tester) async {
      await open(tester);
      await tap(tester, find.text('Клиенты'));
      await tap(tester, find.byTooltip('Добавить контакт'));
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Выберите клиента'), findsNWidgets(2));

      await tap(tester, find.byIcon(Icons.expand_more_rounded));
      expect(find.text('Архивный клиент'), findsNothing);
      await tap(tester, find.byKey(const ValueKey('beta')));
      await tester.enterText(
        find.byKey(const ValueKey('contact-name')),
        'Боб Смит',
      );
      await tap(tester, find.text('Сохранить'));
      expect(repository.calls, contains('add beta Боб Смит'));
      expect(find.text('Боб Смит'), findsOneWidget);
      expect(find.text('Alice Brown'), findsOneWidget);
    });

    testWidgets('only managers add client contacts', (tester) async {
      await open(tester, canManageClients: false);
      await tap(tester, find.text('Клиенты'));
      expect(find.byTooltip('Добавить контакт'), findsNothing);
    });

    testWidgets('warns about contacts that did not load', (tester) async {
      repository.peopleFailures['beta'] = const ServerException('500');
      await open(tester);
      await tap(tester, find.text('Клиенты'));
      expect(find.text('Часть контактов не загрузилась'), findsOneWidget);
      repository.peopleFailures.clear();
      await tap(tester, find.text('Повторить'));
      expect(find.text('Часть контактов не загрузилась'), findsNothing);
      expect(find.text('Alice Brown'), findsOneWidget);
    });

    testWidgets('uses a side rail and two columns in landscape', (
      tester,
    ) async {
      await open(tester, size: const Size(900, 420));
      expect(find.byType(NavigationRail), findsOneWidget);
      final tiles = find.byType(ContactTile);
      expect(
        tester.getCenter(tiles.at(0)).dy,
        tester.getCenter(tiles.at(1)).dy,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
