import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_models.dart';
import 'package:kosta_legal/features/inventory/presentation/bloc/inventory_cubit.dart';
import 'package:kosta_legal/features/inventory/presentation/bloc/inventory_tag_cubit.dart';
import 'package:kosta_legal/features/inventory/presentation/pages/inventory_page.dart';
import 'package:kosta_legal/features/inventory/presentation/pages/inventory_tag_page.dart';

import 'inventory_test_support.dart';

Widget _app(Widget home, {bool dark = false}) => MaterialApp(
  theme: AppTheme.light,
  darkTheme: AppTheme.dark,
  themeMode: dark ? ThemeMode.dark : ThemeMode.light,
  locale: const Locale('ru'),
  supportedLocales: const [Locale('ru')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

void main() {
  late FakeInventoryRepository repository;
  late FakeInventoryExporter exporter;
  late FakeInventoryFiles files;
  late List<String> opened;
  String? scanned;

  setUp(() {
    repository = FakeInventoryRepository();
    exporter = FakeInventoryExporter();
    files = FakeInventoryFiles();
    opened = [];
    scanned = null;
  });

  Future<InventoryCubit> open(
    WidgetTester tester, {
    String role = 'IT отдел',
    Size size = const Size(430, 900),
    bool dark = false,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final cubit = InventoryCubit(
      repository: repository,
      exporter: exporter,
      role: role,
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      _app(
        BlocProvider.value(
          value: cubit,
          child: InventoryPage(
            onOpenTag: (code) async => opened.add(code),
            files: files,
            scan: (_) async => scanned,
          ),
        ),
        dark: dark,
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openItem(WidgetTester tester, String name) =>
      tap(tester, find.text(name));

  group('layout', () {
    testWidgets('shows counters, items and tabs', (tester) async {
      await open(tester);
      expect(find.byType(FloatingNavBar), findsOneWidget);
      expect(find.text('HP ProBook 450 G9'), findsOneWidget);
      expect(find.text('Ноутбуки · KL-EQ-0012'), findsOneWidget);
      expect(find.text('Иван Петров'), findsOneWidget);
      expect(find.text('Acer Aspire A515-54'), findsNothing);
    });

    testWidgets('uses a side rail in landscape', (tester) async {
      await open(tester, size: const Size(820, 390));
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(FloatingNavBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('fits a narrow phone with large text in the dark theme', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, size: const Size(320, 640), dark: true);
      await openItem(tester, 'HP ProBook 450 G9');
      await tap(tester, find.text('Изменить'));
      await tap(tester, find.text('Отмена'));
      expect(tester.takeException(), isNull);
    });
  });

  group('access', () {
    testWidgets('a lawyer only looks', (tester) async {
      await open(tester, role: 'Юрист');
      expect(find.text('Категории'), findsNothing);
      expect(find.byTooltip('Добавить позицию'), findsNothing);

      await openItem(tester, 'HP ProBook 450 G9');
      expect(find.text('Скачать'), findsOneWidget);
      for (final label in ['Изменить', 'Открепить', 'В архив', 'Удалить']) {
        expect(find.text(label), findsNothing);
      }
      expect(find.text('Закреплено'), findsNWidgets(3));
      expect(find.text('Иван Петров'), findsNothing);
    });

    testWidgets('an office manager edits items but not categories', (
      tester,
    ) async {
      await open(tester, role: 'Офис-менеджер');
      expect(find.byTooltip('Добавить позицию'), findsOneWidget);
      expect(find.text('Категории'), findsNothing);
    });
  });

  group('list', () {
    testWidgets('an error offers a retry', (tester) async {
      repository.failure = const ServerException('Сервер недоступен');
      await open(tester);
      expect(find.text('Сервер недоступен'), findsOneWidget);

      repository.failure = null;
      await tap(tester, find.text('Повторить'));
      expect(find.text('HP ProBook 450 G9'), findsOneWidget);
    });

    testWidgets('an empty list offers to add the first item', (tester) async {
      repository.store = [];
      await open(tester);
      await tap(tester, find.text('Добавить первую'));
      expect(find.text('Новая позиция'), findsOneWidget);
    });

    testWidgets('filters by status and archive, then resets', (tester) async {
      final cubit = await open(tester);
      await tap(tester, find.byTooltip('Фильтры'));
      await tap(tester, find.text('Списано'));
      await tap(tester, find.text('С архивом'));
      await tap(tester, find.text('Показать'));

      expect(cubit.state.filters.status, 'written_off');
      expect(cubit.state.filters.extraCount, 2);
      expect(find.text('Acer Aspire A515-54'), findsOneWidget);
      expect(find.text('HP ProBook 450 G9'), findsNothing);

      await tap(tester, find.byTooltip('Фильтры'));
      await tap(tester, find.text('Сбросить'));
      await tap(tester, find.text('Показать'));
      expect(cubit.state.filters.isEmpty, isTrue);
      expect(find.text('HP ProBook 450 G9'), findsOneWidget);
    });

    testWidgets('exports the chosen category', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Выгрузить в Excel'));
      expect(find.text('Сначала выберите категорию в фильтре'), findsOneWidget);
      expect(files.saved, isEmpty);

      await tap(tester, find.text('Все категории'));
      await tap(tester, find.text('Мониторы').last);
      expect(find.text('HP ProBook 450 G9'), findsNothing);
      await tap(tester, find.byTooltip('Выгрузить в Excel'));
      expect(files.saved, ['sheet.xlsx']);
      expect(exporter.calls, ['sheet Мониторы 1']);
    });
  });

  group('item', () {
    testWidgets('shows monitor specs apart from the notes', (tester) async {
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      expect(find.text('Характеристики монитора'), findsOneWidget);
      expect(find.text('2560×1440'), findsOneWidget);
      expect(find.text('Стоит в переговорной'), findsOneWidget);
      expect(find.textContaining('--- монитор'), findsNothing);
    });

    testWidgets('is assigned to a found person and returned', (tester) async {
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('Закрепить'));
      await tester.enterText(find.byType(TextField), 'бухг');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(7)), findsNothing);
      await tap(tester, find.byKey(const ValueKey(8)));
      expect(repository.calls, contains('assign dell 8'));

      await tap(tester, find.text('Открепить'));
      expect(repository.calls, contains('unassign dell'));
      expect(find.text('Закрепить'), findsOneWidget);
    });

    testWidgets('goes to the archive and back', (tester) async {
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('В архив'));
      expect(find.text('В архиве'), findsOneWidget);
      await tap(tester, find.text('Вернуть'));
      expect(repository.calls, contains('setArchived dell false'));
    });

    testWidgets('a refusal stays visible in the card', (tester) async {
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      repository.failure = const ServerException('Недостаточно прав');
      await tap(tester, find.text('В архив'));
      expect(find.text('Недостаточно прав'), findsOneWidget);
    });

    testWidgets('is deleted only after a confirmation', (tester) async {
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('Удалить'));
      expect(find.text('Удалить позицию?'), findsOneWidget);
      await tap(tester, find.text('Отмена'));
      expect(repository.calls, isNot(contains('deleteItem dell')));

      await tap(tester, find.text('Удалить'));
      await tap(tester, find.text('Удалить').last);
      expect(repository.calls, contains('deleteItem dell'));
      expect(find.text('Dell UltraSharp 27'), findsNothing);
      expect(find.text('Позиция удалена'), findsOneWidget);
    });

    testWidgets('is downloaded in the chosen format', (tester) async {
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('Скачать'));
      await tap(tester, find.byIcon(Icons.description_outlined));
      expect(files.saved, ['card.docx']);
      expect(find.text('Карточка сохранена'), findsOneWidget);
    });
  });

  group('form', () {
    final name = find.byKey(const ValueKey('inventory-name'));
    final number = find.byKey(const ValueKey('inventory-number'));

    Future<void> fill(WidgetTester tester, Finder field, String text) async {
      await tester.enterText(
        find.descendant(of: field, matching: find.byType(TextField)),
        text,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('creates an item with a scanned number', (tester) async {
      scanned = 'KL-EQ-0100';
      await open(tester);
      await tap(tester, find.byTooltip('Добавить позицию'));
      await tap(tester, find.text('Сохранить'));
      expect(repository.lastDraft, isNull);
      expect(find.text('Новая позиция'), findsOneWidget);

      await fill(tester, name, 'ThinkPad X1');
      await tap(tester, find.text('Выберите'));
      await tap(tester, find.text('Ноутбуки').last);
      await tap(tester, find.byTooltip('Сканировать QR'));
      await tap(tester, find.text('Сохранить'));

      expect(repository.lastDraft!.name, 'ThinkPad X1');
      expect(repository.lastDraft!.categoryId, 1);
      expect(repository.lastDraft!.inventoryNumber, 'KL-EQ-0100');
      expect(repository.lastDraft!.status, 'in_stock');
      expect(find.text('Позиция «ThinkPad X1» добавлена'), findsOneWidget);
    });

    testWidgets('keeps monitor specs when only the name changes', (
      tester,
    ) async {
      final before = repository.store
          .firstWhere((i) => i.uuid == 'dell')
          .description;
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('Изменить'));
      await fill(tester, name, 'Dell U2723');
      await tap(tester, find.text('Сохранить'));
      expect(repository.lastDraft!.description, before);
      expect(find.text('Dell U2723'), findsWidgets);
    });

    testWidgets('keeps monitor specs while categories are unavailable', (
      tester,
    ) async {
      final before = repository.store
          .firstWhere((i) => i.uuid == 'dell')
          .description;
      repository.categoryList = const [];
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('Изменить'));
      await tap(tester, find.text('Сохранить'));
      expect(repository.lastDraft!.description, before);
    });

    testWidgets('a server refusal keeps the entered data', (tester) async {
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('Изменить'));
      await fill(tester, number, 'KL-EQ-0012');
      repository.failure = const ServerException('Номер уже занят');
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Номер уже занят'), findsOneWidget);
      expect(find.text('Редактировать позицию'), findsOneWidget);
      expect(
        find.descendant(of: number, matching: find.text('KL-EQ-0012')),
        findsOneWidget,
      );
    });

    testWidgets('asks before dropping changes', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Добавить позицию'));
      await fill(tester, name, 'Черновик');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Закрыть без сохранения?'), findsOneWidget);
      await tap(tester, find.text('Остаться'));
      expect(find.text('Черновик'), findsOneWidget);

      await tap(tester, find.text('Отмена'));
      await tap(tester, find.text('Закрыть'));
      expect(find.text('Новая позиция'), findsNothing);
    });

    testWidgets('an unchanged form closes at once', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Добавить позицию'));
      await tap(tester, find.text('Отмена'));
      expect(find.text('Закрыть без сохранения?'), findsNothing);
      expect(find.text('Новая позиция'), findsNothing);
    });

    testWidgets('rejects an oversized photo and accepts a normal one', (
      tester,
    ) async {
      files.image = const InventoryLocalFile(
        path: 'big.jpg',
        name: 'big.jpg',
        size: 11 * 1024 * 1024,
      );
      await open(tester);
      await openItem(tester, 'Dell UltraSharp 27');
      await tap(tester, find.text('Изменить'));
      await tap(tester, find.text('Добавить фото'));
      expect(find.text('big.jpg'), findsNothing);

      files.image = const InventoryLocalFile(
        path: 'ok.jpg',
        name: 'ok.jpg',
        size: 1024,
      );
      await tap(tester, find.text('Добавить фото'));
      expect(find.text('ok.jpg'), findsOneWidget);
      await tap(tester, find.text('Сохранить'));
      expect(repository.lastDraft!.photo!.name, 'ok.jpg');
    });
  });

  group('categories', () {
    testWidgets('a tap shows the items of the category', (tester) async {
      final cubit = await open(tester);
      await tap(tester, find.text('Категории'));
      expect(find.text('3 категории'), findsOneWidget);
      await tap(tester, find.text('Мониторы'));
      expect(cubit.state.filters.categoryId, 2);
      expect(find.text('Dell UltraSharp 27'), findsOneWidget);
      expect(find.text('HP ProBook 450 G9'), findsNothing);
    });

    testWidgets('are added, changed and deleted', (tester) async {
      await open(tester);
      await tap(tester, find.text('Категории'));
      await tap(tester, find.byTooltip('Добавить категорию'));
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Укажите название категории'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Телефоны');
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Телефоны'), findsOneWidget);

      await tap(tester, find.byTooltip('Действия с категорией').first);
      await tap(tester, find.text('Изменить'));
      await tester.enterText(find.byType(TextField).first, 'Лэптопы');
      await tap(tester, find.text('Сохранить'));
      expect(repository.calls, contains('updateCategory 1 Лэптопы'));

      await tap(tester, find.byTooltip('Действия с категорией').first);
      await tap(tester, find.text('Удалить'));
      await tap(tester, find.text('Удалить').last);
      expect(
        repository.calls.where((c) => c.startsWith('deleteCategory')),
        hasLength(1),
      );
    });
  });

  group('stickers', () {
    testWidgets('are printed and saved from one document', (tester) async {
      await open(tester);
      await tap(tester, find.text('QR-коды'));
      await tap(tester, find.byTooltip('Печать'));
      await tap(tester, find.byTooltip('Скачать PDF'));
      expect(files.printed, ['qr.pdf']);
      expect(files.saved, ['qr.pdf']);
      expect(exporter.calls, ['qr']);
    });

    testWidgets('open an item by a tap or a scan', (tester) async {
      await open(tester);
      await tap(tester, find.text('QR-коды'));
      await tap(tester, find.text('KL-EQ-0002'));
      await tap(tester, find.text('Сканировать'));
      expect(opened, ['KL-EQ-0002']);

      scanned = 'KL-EQ-0005';
      await tap(tester, find.text('Сканировать'));
      expect(opened, ['KL-EQ-0002', 'KL-EQ-0005']);
    });
  });

  group('sticker page', () {
    Future<void> openTag(
      WidgetTester tester,
      String code, {
      String role = 'IT отдел',
    }) async {
      final cubit = InventoryTagCubit(
        repository: repository,
        rawCode: code,
        role: role,
      )..load();
      addTearDown(cubit.close);
      await tester.pumpWidget(
        _app(
          BlocProvider.value(
            value: cubit,
            child: InventoryTagPage(
              onOpenInventory: () => opened.add('inventory'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows a known item', (tester) async {
      await openTag(tester, 'KL-EQ-0012');
      expect(find.text('HP ProBook 450 G9'), findsOneWidget);
      await tap(tester, find.text('Открыть инвентаризацию'));
      expect(opened, ['inventory']);
    });

    testWidgets('registers a free sticker', (tester) async {
      await openTag(tester, 'KL-EQ-0400');
      await tap(tester, find.text('Добавить технику'));
      await tester.enterText(find.byType(TextField).first, 'Роутер');
      await tap(tester, find.text('Сохранить'));
      expect(repository.lastDraft!.name, 'Роутер');
      expect(repository.lastDraft!.inventoryNumber, 'KL-EQ-0400');
      expect(find.text('Роутер'), findsOneWidget);
    });

    testWidgets('a viewer cannot register it', (tester) async {
      await openTag(tester, 'KL-EQ-0400', role: 'Юрист');
      expect(find.text('Добавить технику'), findsNothing);
    });

    testWidgets('explains a foreign code', (tester) async {
      await openTag(tester, 'abc');
      expect(find.text('Код не распознан'), findsOneWidget);
    });
  });
}
