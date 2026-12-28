import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/file_manager/domain/file_logic.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/uploads_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/files_ui.dart';
import 'package:kosta_legal/features/file_manager/presentation/pages/file_manager_page.dart';

import '../../support/fake_file_device.dart';
import 'file_admin_support.dart';
import 'file_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeDisk disk;
  late FakeMatters matters;
  late FakeContents contents;
  late FakeUploads uploads;
  late FakeAccess access;
  late FakeAdmin admin;
  late FakeFileDevice device;
  late List<Uri> launched;

  setUp(() {
    disk = FakeDisk();
    matters = FakeMatters();
    contents = FakeContents();
    uploads = FakeUploads();
    access = FakeAccess();
    admin = FakeAdmin();
    device = FakeFileDevice();
    launched = [];
  });

  Future<void> open(
    WidgetTester tester, {
    String? tab,
    bool deleted = true,
    Size size = const Size(360, 780),
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final queue = UploadsCubit(uploads: uploads);
    addTearDown(queue.close);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.light,
        home: FileManagerPage(
          userId: 7,
          canSeeDeleted: deleted,
          env: FilesEnv(
            disk: disk,
            matters: matters,
            contents: contents,
            uploads: uploads,
            queue: queue,
            access: access,
            admin: admin,
            device: device,
            launch: (uri) async {
              launched.add(uri);
              return true;
            },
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

  Future<void> write(WidgetTester tester, String text, String button) async {
    await tester.enterText(find.byType(TextField).last, text);
    await tester.pumpAndSettle();
    await tap(tester, find.text(button).last);
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    group('${platform.name}:', () {
      testWidgets('folders open, crumbs and system back return', (
        tester,
      ) async {
        await open(tester);
        expect(find.text('Пустая папка'), findsOneWidget);
        await tap(tester, find.text('Договоры'));
        expect(find.text('Аренда.pdf'), findsOneWidget);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('crumb-null'))).dx,
          lessThan(24),
        );
        await tap(tester, find.byKey(const ValueKey('crumb-null')));
        expect(find.text('Отчёт 2.txt'), findsOneWidget);
        await tap(tester, find.text('Договоры'));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Отчёт 2.txt'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('search shows where a file lies', (tester) async {
        await open(tester);
        await tester.enterText(find.byType(TextField), 'аренда');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(find.textContaining('Диск / Договоры'), findsOneWidget);
        await tap(tester, find.byTooltip('Действия: Аренда.pdf'));
        await tap(tester, find.text('Открыть расположение'));
        expect(disk.calls.last, 'browse f1 false');
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
      }, variant: variant);

      testWidgets('a folder is created, renamed and removed', (tester) async {
        await open(tester);
        await tap(tester, find.byTooltip('Добавить'));
        await tap(tester, find.text('Новая папка'));
        await write(tester, 'А/Б', 'Создать');
        expect(disk.calls, contains('create А/Б null'));
        await tap(tester, find.byTooltip('Действия: Договоры'));
        await tap(tester, find.text('Переименовать'));
        await write(tester, 'А/Б', 'Сохранить');
        expect(find.textContaining('не может содержать'), findsOneWidget);
        await tap(tester, find.byTooltip('Действия: Договоры'));
        await tap(tester, find.text('Переименовать'));
        await write(tester, 'Акты', 'Сохранить');
        expect(disk.calls, contains('rename f1 Акты'));
        await tap(tester, find.byTooltip('Действия: Договоры'));
        await tap(tester, find.text('Удалить'));
        await tap(tester, find.text('Удалить').last);
        expect(disk.calls, contains('remove f1'));
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('several items are moved and downloaded together', (
        tester,
      ) async {
        await open(tester);
        await tester.longPress(find.text('Договоры'));
        await tester.pumpAndSettle();
        await tap(tester, find.text('Отчёт 2.txt'));
        expect(find.text('Выбрано: 2'), findsOneWidget);
        await tap(tester, find.byTooltip('Переместить'));
        expect(find.text('Договоры / 2026'), findsNothing);
        await tap(tester, find.byKey(const ValueKey('folder-place-f2')));
        expect(disk.calls, contains('move f1,d2 f2'));
        expect(find.text('Выбрано: 2'), findsNothing);
        await tester.longPress(find.text('Договоры'));
        await tester.pumpAndSettle();
        await tap(tester, find.byTooltip('Скачать'));
        expect(disk.calls.last, 'zip f1 Договоры');
        expect(launched.single.path, '/zip');
      }, variant: variant);

      testWidgets('readers can only look and copy', (tester) async {
        disk.level = FileLevel.read;
        await open(tester, deleted: false);
        expect(find.byTooltip('Добавить'), findsNothing);
        expect(find.textContaining('только на просмотр'), findsOneWidget);
        await tap(tester, find.byTooltip('Действия: Договоры'));
        expect(find.text('Удалить'), findsNothing);
        expect(find.text('Доступ к папке'), findsNothing);
        expect(find.text('Скачать ZIP'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, find.byTooltip('Действия с папкой'));
        expect(find.text('Удалённые файлы'), findsNothing);
      }, variant: variant);

      testWidgets('uploads show progress and refresh the folder', (
        tester,
      ) async {
        final gate = uploads.gate = Completer();
        device.files = const [(path: '/s.pdf', name: 'скан.pdf', size: 1000)];
        await open(tester);
        await tap(tester, find.byTooltip('Добавить'));
        await tap(tester, find.text('Загрузить файлы'));
        await tap(tester, find.text('Файл'));
        uploads.progress!(500);
        await tester.pumpAndSettle();
        expect(find.text('Загружается: 1 · 50%'), findsOneWidget);
        final browsed = disk.calls.length;
        gate.complete((outcome: UploadOutcome.created, name: 'скан.pdf'));
        await tester.pumpAndSettle();
        expect(disk.calls.skip(browsed), ['browse null false']);
        await tap(tester, find.text('Загрузка завершена'));
        expect(find.text('скан.pdf'), findsOneWidget);
        await tap(tester, find.text('Очистить'));
        expect(find.text('Загрузок нет'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('an empty file is refused', (tester) async {
        device.files = const [(path: '/e', name: 'пусто.txt', size: 0)];
        await open(tester);
        await tap(tester, find.byTooltip('Добавить'));
        await tap(tester, find.text('Загрузить файлы'));
        await tap(tester, find.text('Файл'));
        expect(uploads.calls, isEmpty);
        expect(find.text('«пусто.txt»: Файл пустой'), findsOneWidget);
      }, variant: variant);

      testWidgets('folder rights are given and taken away', (tester) async {
        await open(tester);
        await tap(tester, find.byTooltip('Действия: Договоры'));
        await tap(tester, find.text('Доступ к папке'));
        await tap(tester, find.text('Добавить сотрудника'));
        expect(find.byKey(const ValueKey('file-person-5')), findsNothing);
        await tap(tester, find.byKey(const ValueKey('file-person-6')));
        await tap(tester, find.text('Редактирование'));
        expect(disk.calls, contains('grant f1 6 edit'));
        await tap(tester, find.byTooltip('Убрать: Анна'));
        await tap(tester, find.text('Убрать').last);
        expect(disk.calls, contains('revoke f1 5'));
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('a deleted file returns', (tester) async {
        await open(tester);
        await tap(tester, find.byTooltip('Действия с папкой'));
        await tap(tester, find.text('Удалённые файлы'));
        expect(find.text('Вернуть'), findsOneWidget);
        await tap(tester, find.text('Вернуть'));
        expect(disk.calls, contains('restore x'));
        expect(find.text('старый.pdf'), findsNothing);
        expect(find.text('вложение.pdf'), findsOneWidget);
      }, variant: variant);

      testWidgets('a text file is shown and saved', (tester) async {
        await open(tester);
        await tap(tester, find.text('Отчёт 2.txt'));
        expect(contents.calls, ['content d2 null true']);
        expect(find.text('Содержимое файла'), findsOneWidget);
        await tap(tester, find.byTooltip('Скачать'));
        expect(device.saved, ['Отчёт 2.txt']);
      }, variant: variant);

      testWidgets('an archive opens inside', (tester) async {
        disk.root = const [
          DiskItem(
            id: 'z',
            name: 'a.zip',
            kind: FileKind.archive,
            size: 90 * 1024 * 1024,
          ),
        ];
        await open(tester);
        await tap(tester, find.text('a.zip'));
        expect(find.text('Защищён паролем'), findsOneWidget);
        await tap(tester, find.text('внутри.txt'));
        expect(contents.calls.last, 'entry 1');
        expect(find.text('Содержимое файла'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, find.byTooltip('Скачать'));
        expect(launched.single.path, '/z');
        expect(device.saved, isEmpty);
      }, variant: variant);

      testWidgets('a letter shows its text and attachments', (tester) async {
        disk.root = const [
          DiskItem(id: 'e', name: 'a.eml', kind: FileKind.email, size: 90),
        ];
        await open(tester);
        await tap(tester, find.text('a.eml'));
        expect(find.text('Добрый день'), findsOneWidget);
        await tap(tester, find.text('скан.txt'));
        expect(contents.calls.last, 'attachment 0');
      }, variant: variant);

      testWidgets('matters open with folders and documents', (tester) async {
        await open(tester, tab: 'Дела');
        expect(find.text('Сделка'), findsOneWidget);
        expect(find.text('Налоги'), findsNothing);
        await tap(tester, find.text('Все'));
        expect(find.text('Налоги'), findsOneWidget);
        await tap(tester, find.text('Сделка'));
        expect(find.text('Документ 1.txt'), findsOneWidget);
        await tap(tester, find.text('Письма'));
        expect(find.text('Входящие'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Документ 1.txt'), findsOneWidget);
        await tap(tester, find.byTooltip('Действия: Письма'));
        await tap(tester, find.text('Переместить'));
        expect(find.byKey(const ValueKey('folder-place-b')), findsNothing);
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('documents are found across matters', (tester) async {
        await open(tester, tab: 'Дела');
        await tap(tester, find.text('Документы'));
        await tester.enterText(find.byType(TextField), 'иск');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(find.text('Найдено: 1'), findsOneWidget);
        expect(find.textContaining('Альфа · Сделка'), findsOneWidget);
      }, variant: variant);

      testWidgets('access to a matter is requested', (tester) async {
        matters.manager = false;
        await open(tester, tab: 'Дела');
        await tap(tester, find.byTooltip('Запросить доступ'));
        await tap(tester, find.text('Отправить'));
        expect(find.text('Выберите дело'), findsWidgets);
        await tap(tester, find.text('Выберите дело').last);
        await tap(tester, find.byKey(const ValueKey('request-matter-m9')));
        await tap(tester, find.text('Редактирование'));
        await tester.enterText(find.byType(TextField).last, 'Иск');
        await tap(tester, find.text('Отправить'));
        expect(matters.calls, contains('request m9 edit Иск'));
        expect(find.text('Запрос отправлен партнёрам'), findsOneWidget);
      }, variant: variant);

      testWidgets('a document is taken and returned with a version', (
        tester,
      ) async {
        await open(tester, tab: 'Дела');
        await tap(tester, find.text('Сделка'));
        await tap(tester, find.text('Документ 1.txt'));
        await tap(tester, find.text('Взять на редактирование'));
        expect(matters.calls, contains('checkout 1'));
        await tap(tester, find.text('Вернуть с новой версией'));
        await tap(tester, find.text('Файл'));
        await write(tester, 'Правки', 'Вернуть');
        expect(matters.calls, contains('checkin 1 scan.jpg "Правки"'));
        await tester.drag(find.text('Свойства'), const Offset(0, 400));
        await tester.pumpAndSettle();
        expect(find.text('Взять на редактирование'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(matters.calls.last, 'browse m1 null');
        expect(tester.takeException(), isNull);
      }, variant: variant);

      testWidgets('document properties are changed', (tester) async {
        await open(tester, tab: 'Дела');
        await tap(tester, find.text('Сделка'));
        await tap(tester, find.text('Документ 1.txt'));
        await tap(tester, find.text('Вид документа'));
        await tap(tester, find.text('Договор'));
        expect(matters.calls, contains('update 1 null agreement null'));
        await tap(tester, find.text('Описание'));
        await write(tester, 'Аренда', 'Сохранить');
        expect(matters.calls, contains('update 1 null null Аренда'));
        await tap(tester, find.text('Папка'));
        await tap(tester, find.byKey(const ValueKey('folder-place-b')));
        expect(matters.calls, contains('moveDocument 1 b'));
        await tap(tester, find.byTooltip('Восстановить версию 1'));
        await tap(tester, find.text('Восстановить').last);
        expect(matters.calls, contains('restoreVersion 1 1'));
        expect(find.text('Загрузка'), findsNothing);
        await tap(tester, find.text('Показать всё (10)'));
        expect(find.text('Загрузка'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tap(tester, find.text('В корзину'));
        await tap(tester, find.text('В корзину').last);
        expect(matters.calls, contains('delete 1'));
        expect(find.text('Свойства'), findsNothing);
      }, variant: variant);

      testWidgets('viewers do not download matter documents', (tester) async {
        matters
          ..manager = false
          ..level = FileLevel.read
          ..doc = testDoc('1', name: 'Макет.dwg', kind: FileKind.file);
        await open(tester, tab: 'Дела');
        await tap(tester, find.text('Сделка'));
        expect(find.byTooltip('Добавить'), findsNothing);
        await tap(tester, find.text('Макет.dwg'));
        expect(find.text('Скачать'), findsNothing);
        expect(find.text('Взять на редактирование'), findsNothing);
        expect(find.text('В корзину'), findsNothing);
        await tap(tester, find.text('Просмотр').first);
        expect(find.textContaining('только управляющие'), findsOneWidget);
        expect(find.byTooltip('Скачать'), findsNothing);
        expect(contents.calls, isEmpty);
      }, variant: variant);

      testWidgets('favorites lead to matters and documents', (tester) async {
        await open(tester, tab: 'Избранное');
        expect(find.text('Любимый.txt'), findsOneWidget);
        expect(find.text('Недавний.txt'), findsOneWidget);
        await tap(tester, find.text('Письма'));
        expect(matters.calls.last, 'browse m1 a');
        expect(find.text('Входящие'), findsOneWidget);
      }, variant: variant);

      testWidgets('trash restores and hides', (tester) async {
        matters.superAdmin = true;
        await open(tester, tab: 'Корзина');
        expect(find.byTooltip('Убрать из корзины: Письма'), findsNothing);
        await tap(tester, find.byTooltip('Восстановить: Письма'));
        expect(matters.calls, contains('restoreTrash t2'));
        await tap(tester, find.byTooltip('Убрать из корзины: Черновик.docx'));
        await tap(tester, find.text('Убрать'));
        expect(matters.calls, contains('purge t1'));
        await tap(tester, find.text('Архив'));
        expect(find.text('Архив пуст'), findsOneWidget);
      }, variant: variant);

      testWidgets('managers decide on requests', (tester) async {
        await open(tester, tab: 'Запросы');
        expect(matters.calls, contains('requests false'));
        expect(find.textContaining('подготовить иск'), findsOneWidget);
        await tap(tester, find.text('Одобрить'));
        await tap(tester, find.text('Редактирование'));
        expect(matters.calls, contains('decide r1 edit'));
        expect(find.text('Запросов нет'), findsOneWidget);
      }, variant: variant);

      testWidgets('employees only see their requests', (tester) async {
        matters.manager = false;
        await open(tester, tab: 'Запросы');
        expect(matters.calls, contains('requests true'));
        expect(find.text('Спор'), findsOneWidget);
        expect(find.text('Одобрить'), findsNothing);
      }, variant: variant);

      testWidgets('the disk works without the matters service', (tester) async {
        matters.error = 'Сервис недоступен';
        await open(tester);
        expect(find.text('Договоры'), findsOneWidget);
        await tap(tester, find.text('Дела'));
        expect(find.text('Сервис недоступен'), findsOneWidget);
        matters.error = null;
        await tap(tester, find.text('Повторить'));
        expect(find.text('Сделка'), findsOneWidget);
      }, variant: variant);

      testWidgets('narrow screens and large text fit', (tester) async {
        matters.doc = testDoc(
          '1',
          name: '${'Очень длинное название документа ' * 4}.txt',
          lockedById: 8,
          lockedBy: 'Константин Константинопольский',
        );
        for (final tab in ['Диск', 'Дела', 'Избранное', 'Корзина', 'Запросы']) {
          await open(tester, tab: tab, size: const Size(320, 640), scale: 1.4);
          expect(tester.takeException(), isNull, reason: tab);
        }
        await open(tester, tab: 'Дела', size: const Size(320, 640), scale: 1.4);
        await tap(tester, find.text('Сделка'));
        expect(tester.takeException(), isNull);
        final doc = find.textContaining('Очень длинное').first;
        await tester.scrollUntilVisible(
          doc,
          120,
          scrollable: find.byType(Scrollable).last,
        );
        await tap(tester, doc);
        expect(tester.takeException(), isNull);
        await open(tester, size: const Size(1100, 800));
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, variant: variant);
    });
  }

  test('the preview limit matches the memory limit', () {
    expect(filePreviewOf('a.pdf', fileMemoryLimit), FilePreview.bytes);
  });
}
