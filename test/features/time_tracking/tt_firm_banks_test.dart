import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_firm_banks_gateway.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_firm_bank.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_firm_banks_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/settings/tt_firm_banks_panel.dart';

import 'tt_firm_banks_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json'},
);

void main() {
  group('domain', () {
    test('names a set by its title, then by bank and currency', () {
      expect(euroBank.label, 'EUR · Основной');
      expect(
        const FirmBank(
          currency: 'RUB',
          values: {FirmBankField.bankName: 'Orient Finans'},
        ).label,
        'Orient Finans · RUB',
      );
      expect(const FirmBank(currency: 'USD').label, 'USD');
    });

    test('picks the set in the invoice currency, else the default one', () {
      expect(firmBankFor('rub', [euroBank, rubBank]), rubBank);
      expect(firmBankFor('USD', [rubBank, euroBank]), euroBank);
      expect(firmBankFor('USD', const []), isNull);
      expect(
        firmBankFor('EUR', const [
          FirmBank(id: 'x'),
          FirmBank(id: 'y', isDefault: true),
        ])?.id,
        'y',
      );
    });
  });

  group('gateway', () {
    final requests = <http.Request>[];
    late http.Response Function(http.Request request) answer;
    late TtFirmBanksGateway gateway;

    setUp(() {
      requests.clear();
      gateway = TtFirmBanksGateway(
        ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://gw.test',
          httpClient: MockClient((request) async {
            requests.add(request);
            return answer(request);
          }),
        ),
      );
    });

    String route([int index = 0]) =>
        '${requests[index].method} '
        '${requests[index].url.toString().replaceFirst('https://gw.test/api/v1/time-tracking/', '')}';

    test('reads sets and skips rows without an id', () async {
      answer = (_) => _json({
        'items': [
          {
            'id': 'b1',
            'title': 'Основной',
            'isDefault': true,
            'accountCurrency': 'uzs',
            'bankName': ' Банк ',
            'swift': null,
          },
          {'title': 'битая строка'},
        ],
      });
      expect(await gateway.list(), const [
        FirmBank(
          id: 'b1',
          isDefault: true,
          currency: 'UZS',
          values: {
            FirmBankField.title: 'Основной',
            FirmBankField.bankName: 'Банк',
          },
        ),
      ]);
      expect(route(), 'GET firm-bank-profiles');
    });

    test('creates, changes, sets default and deletes', () async {
      answer = (request) => request.method == 'DELETE'
          ? http.Response('', 204)
          : _json({'id': 'b1'});
      await gateway.save(
        const FirmBank(
          currency: 'USD',
          isDefault: true,
          values: {FirmBankField.tin: '123'},
        ),
      );
      await gateway.save(const FirmBank(id: 'b 2', currency: 'EUR'));
      await gateway.setDefault('b1');
      await gateway.delete('b1');
      expect(
        [for (var i = 0; i < 4; i++) route(i)],
        [
          'POST firm-bank-profiles',
          'PATCH firm-bank-profiles/b%202',
          'POST firm-bank-profiles/b1/set-default',
          'DELETE firm-bank-profiles/b1',
        ],
      );
      final created = jsonDecode(requests[0].body) as Map<String, dynamic>;
      expect(created['tin'], '123');
      expect(created['bankName'], '');
      expect(created['accountCurrency'], 'USD');
      expect(created['isDefault'], isTrue);
      final changed = jsonDecode(requests[1].body) as Map<String, dynamic>;
      expect(changed.containsKey('isDefault'), isFalse);
    });
  });

  group('cubit', () {
    test('loads and reloads after a change', () async {
      final repository = FakeFirmBanks();
      final cubit = TtFirmBanksCubit(repository);
      await cubit.load();
      expect(cubit.state.banks, [euroBank, rubBank]);
      expect(await cubit.setDefault('rub'), isNull);
      expect(cubit.state.banks.last.isDefault, isTrue);
      expect(cubit.state.busy, isFalse);
      await cubit.close();
    });

    test('keeps the list when an action or a reload fails', () async {
      final repository = FakeFirmBanks();
      final cubit = TtFirmBanksCubit(repository);
      await cubit.load();
      repository.error = const ServerException('Нет доступа');
      expect(await cubit.delete('rub'), 'Нет доступа');
      expect(cubit.state.banks, hasLength(2));
      expect(cubit.state.error, isNull);
      await cubit.load();
      expect(cubit.state.error, 'Нет доступа');
      expect(cubit.state.banks, hasLength(2));
      await cubit.close();
    });
  });

  group('panel', () {
    late FakeFirmBanks repository;

    setUp(() => repository = FakeFirmBanks());

    Future<void> open(
      WidgetTester tester, {
      bool canManage = true,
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
            body: TtFirmBanksPanel(
              canManage: canManage,
              repository: repository,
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

    testWidgets('shows the sets without edit controls for viewers', (
      tester,
    ) async {
      await open(tester, canManage: false);
      expect(find.text('EUR · Основной'), findsOneWidget);
      expect(find.text('По умолчанию'), findsOneWidget);
      expect(find.textContaining('KLEGEU22', findRichText: true), findsOne);
      expect(find.byTooltip('Добавить реквизиты'), findsNothing);
      expect(find.byTooltip('Действия'), findsNothing);
    });

    testWidgets('adds a set', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Добавить реквизиты'));
      await tap(tester, find.text('Добавить'));
      expect(find.text('Заполните хотя бы одно поле'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byKey(const ValueKey('bank-bankName')),
          matching: find.byType(EditableText),
        ),
        'Новый банк',
      );
      await tap(tester, find.text('Добавить'));
      expect(repository.saved.single[FirmBankField.bankName], 'Новый банк');
      expect(repository.saved.single.isDefault, isFalse);
      expect(find.text('Реквизиты добавлены'), findsOneWidget);
    });

    testWidgets('makes a set default and deletes it after a confirmation', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.byTooltip('Действия').last);
      await tap(tester, find.text('Сделать основным'));
      expect(repository.calls, contains('default rub'));
      await tap(tester, find.byTooltip('Действия').last);
      expect(find.text('Сделать основным'), findsNothing);
      await tap(tester, find.text('Удалить'));
      expect(repository.calls, isNot(contains('delete rub')));
      await tap(tester, find.text('Удалить'));
      expect(repository.calls, contains('delete rub'));
      expect(find.text('RUB · Orient'), findsNothing);
    });

    testWidgets('the default switch of the default set is locked', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.byTooltip('Действия').first);
      await tap(tester, find.text('Изменить'));
      final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(tile.value, isTrue);
      expect(tile.onChanged, isNull);
    });

    testWidgets('empty and failed states', (tester) async {
      repository.banks = [];
      await open(tester);
      expect(find.text('Реквизитов пока нет'), findsOneWidget);
      repository.error = const ServerException('Сервер недоступен');
      await open(tester, canManage: false);
      expect(find.text('Сервер недоступен'), findsOneWidget);
    });

    testWidgets(
      'fits a narrow screen with large text',
      (tester) async {
        await open(tester, size: const Size(320, 640), scale: 1.6);
        expect(tester.takeException(), isNull);
        await tap(tester, find.byTooltip('Добавить реквизиты'));
        expect(tester.takeException(), isNull);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  });
}
