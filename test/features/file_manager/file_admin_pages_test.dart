import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/uploads_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/files_ui.dart';
import 'package:kosta_legal/features/file_manager/presentation/pages/file_manager_page.dart';

import '../../support/fake_file_device.dart';
import 'file_admin_support.dart';
import 'file_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeMatters matters;
  late FakeContents contents;
  late FakeAccess access;
  late FakeAdmin admin;
  late FakeFileDevice device;

  Future<void> scroll(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, {bool manager = true}) async {
    matters = FakeMatters()..manager = manager;
    contents = FakeContents();
    access = FakeAccess();
    admin = FakeAdmin();
    device = FakeFileDevice();
    tester.view
      ..physicalSize = const Size(390, 844) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final uploads = FakeUploads();
    final queue = UploadsCubit(uploads: uploads);
    addTearDown(queue.close);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: AppTheme.light,
        home: FileManagerPage(
          userId: 7,
          canSeeDeleted: true,
          env: FilesEnv(
            disk: FakeDisk(),
            matters: matters,
            contents: contents,
            uploads: uploads,
            queue: queue,
            access: access,
            admin: admin,
            device: device,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Дела').last);
    await tester.pumpAndSettle();
  }

  Future<void> section(WidgetTester tester, String name) async {
    await tap(tester, find.byTooltip('Ещё'));
    await tap(tester, find.text(name));
  }

  final both = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('employees see only mail rules', (tester) async {
    await open(tester, manager: false);
    await tap(tester, find.byTooltip('Ещё'));
    expect(find.text('Правила почты'), findsOneWidget);
    expect(find.text('Безопасность'), findsNothing);
    expect(find.text('Мониторинг'), findsNothing);
  }, variant: both);

  testWidgets('clients can be starred and filtered', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('В избранное: Альфа'));
    expect(matters.calls, contains('favorite client c1  true'));
    await tap(tester, find.byTooltip('Только избранные'));
    expect(find.text('Ничего не найдено'), findsOneWidget);
  }, variant: both);

  testWidgets('security: rules are changed, granted and dropped', (
    tester,
  ) async {
    await open(tester);
    await section(tester, 'Безопасность');
    expect(find.text('Стены: 1'), findsOneWidget);
    expect(find.textContaining('Ждут решения: 3'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('security-m1')));
    await tap(tester, find.byKey(const ValueKey('member-5')));
    await tap(tester, find.byKey(const ValueKey('level-Просмотр')));
    await tap(tester, find.text('7 дн.'));
    await tap(tester, find.text('Сохранить'));
    expect(access.calls, contains('put matter m1 5 read'));
    final paused = access.rules.last.terms.suspendedUntil!;
    expect((paused.hour, paused.minute), (23, 59));

    await tap(tester, find.byKey(const ValueKey('member-6')));
    await tap(tester, find.text('Убрать правило'));
    expect(access.calls, contains('drop matter m1 6'));

    await tap(tester, find.byTooltip('Выдать доступ'));
    expect(find.byKey(const ValueKey('staff-5')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('staff-8')));
    await tap(tester, find.byKey(const ValueKey('level-Управление')));
    await tap(tester, find.text('Сохранить'));
    expect(access.calls, contains('put matter m1 8 manage'));

    await tap(tester, find.text('Журнал'));
    expect(admin.filters.last.matterId, 'm1');
    expect(admin.filters.last.actions, contains('folder_inherit'));
  }, variant: both);

  testWidgets('security: pending requests open the requests tab', (
    tester,
  ) async {
    await open(tester);
    await section(tester, 'Безопасность');
    await tap(tester, find.textContaining('Ждут решения: 3'));
    expect(find.text('Нужно подготовить иск'), findsNothing);
    expect(find.textContaining('Нужно подготовить иск'), findsOneWidget);
  }, variant: both);

  testWidgets('folder and file access', (tester) async {
    await open(tester);
    await section(tester, 'Безопасность');
    await tap(tester, find.byKey(const ValueKey('security-m1')));
    await tap(tester, find.text('Файлы'));
    await tap(tester, find.byKey(const ValueKey('place-b')));
    expect(find.text('Наследовать доступ от «Письма»'), findsOneWidget);
    await tap(tester, find.text('Наследовать доступ от «Письма»'));
    expect(access.calls, contains('inherit b false'));

    await tap(tester, find.byKey(const ValueKey('folder-member-5')));
    await tap(tester, find.byKey(const ValueKey('level-Редактирование')));
    await tap(tester, find.text('Сохранить'));
    expect(access.calls, contains('put folder b 5 edit'));

    await tap(tester, find.byKey(const ValueKey('folder-member-6')));
    expect(find.textContaining('закрыта выше по дереву'), findsOneWidget);
    await tap(tester, find.text('Отмена'));

    await tap(tester, find.byTooltip('Файлы: Анна'));
    await tap(tester, find.byKey(const ValueKey('share-file-1')));
    await tap(tester, find.text('Закрыто').last);
    expect(access.calls, contains('put document 1 5 deny'));
  }, variant: both);

  testWidgets('document access: secrecy and personal rules', (tester) async {
    await open(tester);
    await section(tester, 'Безопасность');
    await tap(tester, find.byKey(const ValueKey('security-m1')));
    await tap(tester, find.text('Файлы'));
    await tap(tester, find.byKey(const ValueKey('place-1')));
    await tap(tester, find.text('Конфиденциальный файл'));
    expect(access.calls, contains('restrict 1 true'));
    await tap(tester, find.byTooltip('Открыть файл сотруднику'));
    await tap(tester, find.byKey(const ValueKey('staff-8')));
    await tap(tester, find.text('Сохранить'));
    expect(access.calls, contains('put document 1 8 read'));
  }, variant: both);

  testWidgets('matrix: cells of matters, folders and files', (tester) async {
    await open(tester);
    await section(tester, 'Матрица доступа');
    expect(access.calls, contains('clientMatrix c1'));
    expect(find.text('Налоги'), findsNothing);
    await tap(tester, find.byKey(const ValueKey('cell-Борис, Сделка: Стена')));
    await tap(tester, find.text('Вернуть как в учёте времени'));
    expect(access.calls, contains('drop matter m1 6'));

    await tap(tester, find.text('Папки и файлы'));
    await tap(tester, find.text('Раскрыть всё'));
    expect(find.text('Договор.pdf'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('cell-Анна, Письма: Чтение')));
    await tap(tester, find.byKey(const ValueKey('level-Закрыто')));
    await tap(tester, find.text('Сохранить'));
    expect(access.calls, contains('put folder a 5 deny'));
    await tester.tap(find.byKey(const ValueKey('cell-Мария, Письма: Партнёр')));
    await tester.pumpAndSettle();
    expect(find.text('Сохранить'), findsNothing);
  }, variant: both);

  testWidgets('audit: groups, person and export', (tester) async {
    await open(tester);
    await section(tester, 'Журнал аудита');
    expect(find.text('Договор.pdf'), findsOneWidget);
    await tap(tester, find.text('Отказы'));
    expect(admin.filters.last.actions, {'denied'});
    await tap(tester, find.byKey(const ValueKey('audit-1')));
    expect(admin.filters.last.userId, 5);
    await tap(tester, find.byTooltip('Экспорт CSV'));
    expect(device.saved.single, startsWith('file-manager-audit-'));
  }, variant: both);

  testWidgets('monitoring: password, disk and permanent erase', (tester) async {
    await open(tester);
    await section(tester, 'Мониторинг');
    expect(admin.calls, isEmpty);
    await tester.enterText(find.byType(TextField).last, 'secret');
    await tap(tester, find.text('Открыть'));
    expect(find.textContaining('заполнен на 90%'), findsOneWidget);
    await scroll(tester, find.text('Пересобрать папки'));
    await tap(tester, find.text('Пересобрать папки'));
    expect(admin.calls, contains('rebuild pass'));
    final bin = find.byTooltip('Удалить навсегда: Черновик.docx');
    await scroll(tester, bin);
    await tap(tester, bin);
    expect(admin.calls, isNot(contains('erase t1')));
    await tap(tester, find.text('Удалить навсегда'));
    expect(admin.calls, contains('erase t1'));
    await tap(tester, find.byTooltip('Закрыть мониторинг'));
    expect(find.text('Мониторинг защищён паролем'), findsOneWidget);
  }, variant: both);

  testWidgets('add-in clients and failures', (tester) async {
    await open(tester);
    await section(tester, 'Kosta File');
    expect(find.text('актуальная 1.10.0'), findsOneWidget);
    final failures = find.text('Проблемы со входом · 1');
    final page = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;
    await tester.scrollUntilVisible(failures, 200, scrollable: page);
    await tap(tester, failures);
    expect(find.byKey(const ValueKey('addin-5')), findsNothing);
    final client = find.byKey(const ValueKey('addin-6'));
    await tester.scrollUntilVisible(client, 200, scrollable: page);
    await tap(tester, client);
    expect(find.textContaining('единый вход: ошибка'), findsOneWidget);
  }, variant: both);

  testWidgets('template is edited as lines', (tester) async {
    await open(tester);
    await section(tester, 'Шаблоны');
    await tester.enterText(find.byType(TextField).last, 'A / B\n\na/b\nC');
    await tap(tester, find.text('Сохранить'));
    expect(admin.saved, ['A/B', 'C']);
  }, variant: both);

  testWidgets('mail rules: switch on, create and delete', (tester) async {
    await open(tester, manager: false);
    await section(tester, 'Правила почты');
    await tap(tester, find.text('Автосохранение моей почты'));
    expect(admin.calls, contains('autofile true'));

    await tap(tester, find.byTooltip('Добавить правило'));
    await tap(tester, find.text('Добавить правило'));
    expect(find.textContaining('Укажите отправителя'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'ivan@client.test');
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('всех сотрудников @client.test'));
    await tap(tester, find.text('Выберите дело'));
    expect(find.byKey(const ValueKey('pick-matter-m2')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('pick-matter-m1')));
    await tap(tester, find.text('Добавить правило'));
    expect(admin.draft!.match, '@client.test');
    expect(admin.draft!.matterId, 'm1');
    expect(admin.draft!.folderId, isNull);

    await tap(tester, find.byTooltip('Действия: Все из @client.test'));
    await tap(tester, find.text('Удалить правило'));
    await tap(tester, find.text('Удалить правило').last);
    expect(admin.calls, contains('deleteMailRule r1'));
  }, variant: both);

  testWidgets('matter: duplicates, filters and folder access', (tester) async {
    await open(tester);
    await tap(tester, find.byKey(const ValueKey('matter-m1')));
    await tap(tester, find.byTooltip('Ещё').last);
    await tap(tester, find.text('Дубликаты'));
    await tap(tester, find.text('Оставить только оригинал'));
    await tap(tester, find.text('В корзину'));
    expect(matters.calls, contains('delete 2'));
    expect(matters.calls, isNot(contains('delete 1')));
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap(tester, find.byTooltip('Фильтры'));
    await tap(tester, find.text('Сегодня'));
    await tap(tester, find.text('Применить'));
    expect(find.text('Показано 0 из 1'), findsOneWidget);
    await tap(tester, find.text('Сбросить фильтры'));
    expect(find.byKey(const ValueKey('doc-1')), findsOneWidget);

    await tap(tester, find.byTooltip('Действия: Письма'));
    await tap(tester, find.text('Доступ к папке'));
    expect(access.calls, contains('folder a'));
  }, variant: both);

  testWidgets('a letter attachment goes to the matter', (tester) async {
    await open(tester);
    matters.doc = testDoc('1', name: 'Письмо.eml', kind: FileKind.email);
    await tap(tester, find.byKey(const ValueKey('matter-m1')));
    await tap(tester, find.byTooltip('Просмотр: Письмо.eml'));
    await tap(tester, find.text('В дело'));
    await tap(tester, find.byKey(const ValueKey('folder-place-a')));
    expect(admin.calls, contains('attachment 1 0 a'));
    expect(find.text('Уже в деле: Письма'), findsOneWidget);
  }, variant: both);
}
