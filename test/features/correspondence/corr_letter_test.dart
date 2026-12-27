import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/correspondence/data/corr_letter_docx.dart';
import 'package:kosta_legal/features/correspondence/data/corr_repository_impl.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_letter.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_models.dart';
import 'package:kosta_legal/features/correspondence/presentation/bloc/corr_list_cubit.dart';
import 'package:kosta_legal/features/correspondence/presentation/pages/corr_letter_page.dart';
import 'package:kosta_legal/features/correspondence/presentation/pages/correspondence_page.dart';
import 'package:kosta_legal/features/correspondence/presentation/widgets/corr_card_sheet.dart';
import 'package:xml/xml.dart';

import '../../support/fake_file_device.dart';
import 'corr_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

CorrLetter _with({
  String recipient = 'A',
  String subject = 'B',
  String text = 'C',
  String signatory = 'D',
}) => CorrLetter(
  recipient: recipient,
  subject: subject,
  text: text,
  signatory: signatory,
  date: DateTime(2026, 7, 13),
);

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  group('rules', () {
    test('the first missing field is named', () {
      expect(corrLetterProblem(_with(recipient: ' ')), 'Укажите получателя');
      expect(corrLetterProblem(_with(subject: '')), 'Укажите тему письма');
      expect(corrLetterProblem(_with(text: '\n ')), 'Напишите текст письма');
      expect(
        corrLetterProblem(_with(signatory: '')),
        'Укажите, кто подписывает',
      );
      expect(corrLetterProblem(_with()), isNull);
    });

    test('the file name is safe and dated', () {
      expect(
        corrLetterFileName(letter),
        'ИСХ_Ответ__на_запрос___5_2026-07-13.docx',
      );
      expect(
        corrLetterFileName(_with(subject: ' ')),
        'ИСХ_письмо_2026-07-13.docx',
      );
      expect(
        corrLetterFileName(_with(subject: 'я' * 90)),
        'ИСХ_${'я' * 60}_2026-07-13.docx',
      );
    });

    test('the date is written in words', () {
      expect(corrLetterDate(DateTime(2026, 7, 13)), '13 июля 2026');
    });
  });

  group('docx', () {
    String part(Uint8List bytes, String name) => utf8.decode(
      ZipDecoder().decodeBytes(bytes).findFile(name)!.readBytes()!,
    );

    test('the letter keeps the letterhead order', () {
      final logo = Uint8List.fromList([1, 2, 3]);
      final bytes = buildLetterDocx(
        letter,
        logo: logo,
        qrUrl: 'https://example.test/q',
      );
      final document = XmlDocument.parse(part(bytes, 'word/document.xml'));
      final texts = [
        for (final node in document.findAllElements('w:t')) node.innerText,
      ];
      expect(texts.skip(5), [
        'Исх. № —',
        'Дата: 13 июля 2026',
        'ООО «Ромашка» & Ко',
        'Ташкент',
        'ул. Мира, 1',
        'Уважаемый(ая) Иван Петрович,',
        'Первый абзац.',
        'Второй <абзац>.',
        'С уважением,',
        '_________________________',
        'Azizbek Akhmadjonov',
        'Партнёр',
        'Скачать документ',
      ]);
      final names = ZipDecoder().decodeBytes(bytes).map((file) => file.name);
      expect(names, containsAll(['word/media/logo.png', 'word/media/qr.png']));
    });

    test('a letter without pictures refers to none', () {
      final bytes = buildLetterDocx(_with());
      expect(part(bytes, 'word/document.xml'), isNot(contains('r:embed')));
      expect(part(bytes, 'word/document.xml'), contains('KOSTA LEGAL'));
      expect(
        part(bytes, 'word/_rels/document.xml.rels'),
        isNot(contains('image')),
      );
    });

    test('the code is a square picture with a white margin', () {
      final picture = img.decodePng(letterQrPng('https://example.test/q'))!;
      expect(picture.width, picture.height);
      expect(picture.getPixel(0, 0).r, 255);
      expect(picture.getPixel(33, 33).r, 15);
    });
  });

  group('repository', () {
    late List<String> calls;
    late List<int> uploaded;
    late http.Response Function() qr;
    late CorrRepositoryImpl repository;
    const row = {
      'id': 'd1',
      'direction': 'outgoing',
      'status': 'draft',
      'subject': 'S',
      'counterparty': 'C',
    };

    setUp(() {
      calls = [];
      uploaded = [];
      qr = () => http.Response('{"url":"https://example.test/q"}', 200);
      repository = CorrRepositoryImpl(
        logo: () async => null,
        apiClient: ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://example.test',
          httpClient: MockClient((request) async {
            calls.add('${request.method} ${request.url.path}');
            if (request.url.path.endsWith('download-qr')) return qr();
            uploaded = request.bodyBytes;
            return http.Response.bytes(utf8.encode(jsonEncode(row)), 200);
          }),
        ),
      );
    });

    test('a letter is uploaded with its code', () async {
      final before = Directory.systemTemp
          .listSync()
          .where((entry) => entry.path.contains('letter'))
          .length;
      expect((await repository.attachLetter('d1', letter)).id, 'd1');
      expect(calls, [
        'POST /api/v1/correspondence/d1/download-qr',
        'POST /api/v1/correspondence/d1/attachments',
      ]);
      final body = latin1.decode(uploaded);
      expect(body, contains('word/media/qr.png'));
      expect(body, contains('attachment'));
      expect(
        Directory.systemTemp
            .listSync()
            .where((entry) => entry.path.contains('letter'))
            .length,
        before,
      );
    });

    test('a letter goes without a code when the server has none', () async {
      qr = () => http.Response('{"detail":"no secret"}', 503);
      await repository.attachLetter('d1', letter);
      expect(calls, hasLength(2));
      expect(latin1.decode(uploaded), isNot(contains('word/media/qr.png')));
    });

    test('a draft is corrected and a file is built offline', () async {
      await repository.updateDraft('d1', letter.draft);
      expect(calls.single, 'PATCH /api/v1/correspondence/d1');
      expect(jsonDecode(utf8.decode(uploaded)), {
        'counterparty': 'ООО «Ромашка» & Ко',
        'subject': 'Ответ: на запрос / 5',
      });
      calls.clear();
      final file = await repository.letterFile(letter);
      expect(file.name, endsWith('.docx'));
      expect(calls, isEmpty);
    });
  });

  group('cubit', () {
    late FakeCorrRepository repository;
    late CorrListCubit cubit;

    setUp(() {
      repository = FakeCorrRepository();
      cubit = CorrListCubit(repository: repository, user: authorUser);
    });
    tearDown(() => cubit.close());

    test('a retry reuses the draft that was already created', () async {
      repository.failures['attachLetter'] = const ServerException('Нет сети');
      final failed = await cubit.writeLetter(letter);
      expect(failed.document?.id, 'new');
      expect(failed.error, 'Нет сети');
      expect(cubit.state.direction, CorrDirection.outgoing);
      repository.failures.clear();
      repository.calls.clear();
      final saved = await cubit.writeLetter(letter, draftId: 'new');
      expect(saved.error, isNull);
      expect(repository.calls.take(2), ['update new', 'attachLetter new']);
    });

    test('no draft means nothing to reuse', () async {
      repository.failures['draft'] = const ServerException('Нет сети');
      final failed = await cubit.writeLetter(letter);
      expect(failed.document, isNull);
      expect(failed.error, 'Нет сети');
      expect(repository.calls, ['draft']);
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);
    late FakeCorrRepository repository;
    late FakeFileDevice device;

    Future<void> open(WidgetTester tester) async {
      repository = FakeCorrRepository();
      device = FakeFileDevice();
      tester.view
        ..physicalSize = const Size(360, 780) * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider(
            create: (_) =>
                CorrListCubit(repository: repository, user: authorUser),
            child: CorrespondencePage(repository: repository, device: device),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Исходящие'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Новое исходящее'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Написать на бланке'));
      await tester.pumpAndSettle();
      expect(find.byType(CorrLetterPage), findsOneWidget);
    }

    Future<void> type(WidgetTester tester, String field, String text) async {
      final finder = find.byKey(ValueKey('letter-$field'));
      await tester.ensureVisible(finder);
      await tester.enterText(finder, text);
      await tester.pumpAndSettle();
    }

    Future<void> press(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    testWidgets('a letter is written, downloaded and saved', (tester) async {
      await open(tester);
      await press(tester, 'В черновик');
      expect(find.text('Укажите получателя'), findsOneWidget);
      await type(tester, 'recipient', 'ООО Ромашка');
      await type(tester, 'subject', 'Ответ');
      await type(tester, 'text', 'Текст');
      await press(tester, 'Скачать Word');
      expect(device.saved.single, startsWith('ИСХ_Ответ_'));
      expect(find.text('Файл Word сохранён'), findsOneWidget);

      repository.failures['attachLetter'] = const ServerException('Нет сети');
      await press(tester, 'В черновик');
      expect(find.textContaining('файл письма не загружен'), findsOneWidget);
      expect(find.text('Текст'), findsOneWidget);

      repository.failures.clear();
      await press(tester, 'В черновик');
      expect(repository.calls, contains('update new'));
      expect(repository.letters.last.signatory, 'Azizbek Akhmadjonov');
      expect(find.byType(CorrLetterPage), findsNothing);
      expect(find.byType(CorrCardSheet), findsOneWidget);
    }, variant: variant);

    testWidgets('a started letter is not lost by accident', (tester) async {
      await open(tester);
      await type(tester, 'text', 'Текст');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Закрыть письмо?'), findsOneWidget);
      await press(tester, 'Остаться');
      expect(find.byType(CorrLetterPage), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      await press(tester, 'Закрыть');
      expect(find.byType(CorrLetterPage), findsNothing);
    }, variant: variant);
  }
}
