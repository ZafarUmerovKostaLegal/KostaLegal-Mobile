import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_models.dart';
import 'package:kosta_legal/features/correspondence/presentation/bloc/corr_list_cubit.dart';
import 'package:kosta_legal/core/files/file_device.dart';
import 'package:kosta_legal/core/files/file_preview_page.dart';
import 'package:kosta_legal/features/correspondence/presentation/pages/correspondence_page.dart';

import '../../support/fake_file_device.dart';
import 'corr_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeCorrRepository repository;
  late FakeFileDevice device;

  setUp(() {
    repository = FakeCorrRepository()
      ..documents = [
        corrDoc('Вход', number: 'ВХ-2026/0003'),
        corrDoc(
          'Исход',
          direction: CorrDirection.outgoing,
          status: CorrStatus.pendingReview,
        ),
      ];
    device = FakeFileDevice();
  });

  Future<void> open(
    WidgetTester tester, {
    User? user,
    Size size = const Size(360, 780),
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider(
          key: UniqueKey(),
          create: (_) =>
              CorrListCubit(repository: repository, user: user ?? partnerUser),
          child: CorrespondencePage(repository: repository, device: device),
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

  void showOutgoing(CorrStatus status) => repository.documents = [
    corrDoc('Исход', direction: CorrDirection.outgoing, status: status),
  ];

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    testWidgets('a partner reviews a waiting letter', (tester) async {
      repository.counters = const CorrStats(outgoingPending: 1);
      await open(tester);
      expect(find.text('ВХ-2026/0003'), findsOneWidget);
      await tap(tester, find.text('Исходящие ждут вашего согласования: 1'));
      expect(repository.queries.last['status'], 'pending_review');
      await tap(tester, find.text('Письмо Исход'));
      await tap(tester, find.text('Подтвердить'));
      await tap(tester, find.text('Подтвердить').last);
      expect(repository.calls, contains('approve Исход'));
      expect(find.text('Загрузить скан'), findsOneWidget);
      expect(find.text('ИСХ-2026/0009'), findsWidgets);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a refusal needs a reason', (tester) async {
      await open(tester);
      await tap(tester, find.text('Исходящие'));
      await tap(tester, find.text('Письмо Исход'));
      await tap(tester, find.text('Отклонить'));
      await tester.enterText(find.byType(TextField).last, 'Нет даты');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Отклонить').last);
      expect(repository.calls, contains('reject Исход Нет даты'));
      expect(find.text('Подтвердить'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('incoming mail is marked as received', (tester) async {
      await open(tester);
      await tap(tester, find.text('Письмо Вход'));
      await tap(tester, find.text('Письмо получено'));
      await tap(tester, find.text('Отметить'));
      expect(repository.calls, contains('acknowledge Вход'));
      expect(find.text('Письмо получено'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('incoming mail is registered with a scan', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Новое входящее'));
      await tap(tester, find.text('Сохранить'));
      expect(find.text('Выберите партнёра'), findsNWidgets(2));
      await tap(tester, find.text('Выберите партнёра').first);
      await tap(tester, find.text('Анна Партнёр').last);
      await tester.enterText(
        find.byKey(const ValueKey('corr-counterparty')),
        'Суд',
      );
      await tester.enterText(
        find.byKey(const ValueKey('corr-subject')),
        'Повестка',
      );
      await tap(tester, find.text('Добавить файл'));
      await tap(tester, find.text('Фото из галереи'));
      expect(find.text('scan.jpg'), findsOneWidget);
      await tap(tester, find.text('Сохранить'));
      final draft = repository.drafts.single;
      expect(draft.partner, partner);
      expect(draft.files.single.name, 'scan.jpg');
      expect(device.picks.single, (FileSource.photo, true, false));
      expect(
        find.text('Документ зарегистрирован: ВХ-2026/0001'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('an unsent letter opens as a draft and is sent again', (
      tester,
    ) async {
      repository.failures['submit'] = const ServerException('Сбой');
      await open(tester, user: authorUser);
      await tap(tester, find.text('Исходящие'));
      await tap(tester, find.byTooltip('Новое исходящее'));
      await tap(tester, find.text('Отправить на согласование'));
      await tap(tester, find.text('Выберите партнёра'));
      await tap(tester, find.text('Анна Партнёр').last);
      await tester.enterText(
        find.byKey(const ValueKey('corr-counterparty')),
        'Банк',
      );
      await tester.enterText(
        find.byKey(const ValueKey('corr-subject')),
        'Запрос',
      );
      await tap(tester, find.text('Добавить файл'));
      await tap(tester, find.text('Файл'));
      await tap(tester, find.text('Отправить'));
      expect(
        find.text('Черновик сохранён, но не отправлен. Сбой'),
        findsOneWidget,
      );
      repository.failures.clear();
      await tap(tester, find.text('На согласование'));
      await tap(tester, find.text('Анна Партнёр').last);
      expect(repository.calls.where((call) => call == 'draft'), hasLength(1));
      expect(repository.documents.first.status, CorrStatus.pendingReview);
      expect(find.textContaining('Черновик сохранён'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('files are shown, saved and signed', (tester) async {
      showOutgoing(CorrStatus.awaitingSignature);
      await open(tester, user: authorUser);
      await tap(tester, find.text('Исходящие'));
      await tap(tester, find.text('Письмо Исход'));
      await tap(tester, find.text('letter.pdf'));
      expect(find.text('Страницы PDF'), findsOneWidget);
      Navigator.of(tester.element(find.text('Страницы PDF'))).pop();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Скачать'));
      expect(device.saved, ['letter.pdf']);

      device.files = const [(path: '/a', name: 'a.docx', size: 5)];
      await tap(tester, find.text('Загрузить скан'));
      await tap(tester, find.text('Файл'));
      expect(find.textContaining('должен быть PDF'), findsOneWidget);
      device.files = const [(path: '/a', name: 'a.pdf', size: 5)];
      await tap(tester, find.text('Загрузить скан'));
      await tap(tester, find.text('Файл'));
      expect(repository.calls, contains('upload Исход a.pdf signed'));
      expect(find.text('Завершено'), findsWidgets);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a comment is written', (tester) async {
      await open(tester, user: authorUser);
      await tap(tester, find.text('Письмо Вход'));
      expect(find.byTooltip('Действия с документом'), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('corr-comment')));
      await tester.enterText(
        find.byKey(const ValueKey('corr-comment')),
        'Принято',
      );
      await tap(tester, find.byTooltip('Отправить комментарий'));
      expect(repository.calls, contains('comment Вход Принято'));
      expect(find.text('Комментарии (1)'), findsOneWidget);
      expect(find.text('Принято'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a manager deletes a document', (tester) async {
      await open(tester);
      await tap(tester, find.text('Письмо Вход'));
      await tap(tester, find.byTooltip('Действия с документом'));
      await tap(tester, find.text('Удалить'));
      await tap(tester, find.text('Удалить').last);
      expect(repository.calls, contains('delete Вход'));
      expect(find.text('Документ удалён'), findsOneWidget);
      expect(find.text('Письмо Вход'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('the filter is applied and reset', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Фильтр'));
      await tap(tester, find.text('Все сотрудники'));
      await tap(tester, find.text('Борис Автор'));
      await tap(tester, find.text('Претензия'));
      await tap(tester, find.text('Показать'));
      expect(repository.queries.last['responsibleUserId'], '7');
      expect(repository.queries.last['docType'], 'claim');
      await tap(tester, find.byTooltip('Фильтр'));
      await tap(tester, find.text('Сбросить'));
      expect(repository.queries.last.containsKey('docType'), isFalse);
      expect(tester.takeException(), isNull);
    }, variant: variant);
  }

  testWidgets('a failure offers to repeat', (tester) async {
    repository.failure = const NetworkException();
    await open(tester);
    expect(find.text('Нет подключения к сети'), findsOneWidget);
    expect(find.text('Писем нет'), findsNothing);
    repository.failure = null;
    await tap(tester, find.text('Повторить'));
    expect(find.text('Письмо Вход'), findsOneWidget);
  });

  testWidgets('scrolling brings the next page', (tester) async {
    repository.documents = [for (var i = 0; i < 25; i++) corrDoc('$i')];
    await open(tester);
    await tester.scrollUntilVisible(
      find.text('Письмо 24'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    expect(repository.queries.last['skip'], '20');
  });

  testWidgets('unknown content offers to download it', (tester) async {
    final content = (
      name: 'a.zip',
      bytes: Uint8List.fromList(utf8.encode('PK')),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FilePreviewPage(content: content, device: device),
      ),
    );
    expect(find.text('Предпросмотр недоступен'), findsOneWidget);
  });

  for (final size in const [Size(320, 568), Size(1024, 768)]) {
    testWidgets('a card fits a $size screen', (tester) async {
      await open(tester, size: size);
      await tap(tester, find.text('Письмо Вход'));
      expect(find.text('Письмо получено'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
