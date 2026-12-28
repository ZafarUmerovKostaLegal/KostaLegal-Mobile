import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/outlook_pair/data/outlook_pair_repository_impl.dart';
import 'package:kosta_legal/features/outlook_pair/domain/outlook_pair.dart';
import 'package:kosta_legal/features/outlook_pair/presentation/outlook_pair_cubit.dart';
import 'package:kosta_legal/features/outlook_pair/presentation/outlook_pair_page.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class _Pair implements OutlookPairRepository {
  PairRequest? found = const PairRequest(
    device: 'Outlook · Windows',
    address: '10.0.0.5',
  );
  String? number = '42';
  Object? failure;
  final calls = <String>[];

  void _call(String call) {
    calls.add(call);
    if (failure case final error?) throw error;
  }

  @override
  Future<PairRequest?> request(String code) async {
    _call('request:$code');
    return found;
  }

  @override
  Future<String?> confirm(String code) async {
    _call('confirm:$code');
    return number;
  }

  @override
  Future<void> deny(String code) async => _call('deny:$code');
}

void main() {
  test('код и название устройства', () {
    expect(cleanPairCode(' abcd efgh9'), 'ABCD-EFGH');
    expect(cleanPairCode('ab-1'), 'AB1');
    expect(isPairCodeReady('ABCD-EFG'), isFalse);
    expect(isPairCodeReady('ABCD-EFGH'), isTrue);
    expect(
      pairDeviceLabel('Mozilla/5.0 (Windows NT 10.0) Chrome/1 Edg/2 Outlook'),
      'Outlook · Windows',
    );
    expect(
      pairDeviceLabel('Mozilla/5.0 (iPhone) Mac OS X Safari/1'),
      'Safari · iOS',
    );
    expect(pairDeviceLabel('curl'), 'curl');
    expect(pairDeviceLabel(''), '');
  });

  test('запросы к серверу', () async {
    final requests = <http.Request>[];
    var status = 200;
    final api = OutlookPairRepositoryImpl(
      ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://example.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({
              'device': 'Outlook Windows',
              'requesterIp': '10.0.0.5',
              'sameNetwork': true,
              'number': 42,
            }),
            status,
          );
        }),
      ),
    );
    expect(
      await api.request('ABCD-EFGH'),
      const PairRequest(
        device: 'Outlook · Windows',
        address: '10.0.0.5',
        sameNetwork: true,
      ),
    );
    expect(await api.confirm('ABCD-EFGH'), '42');
    await api.deny('ABCD-EFGH');
    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'GET /api/v1/auth/outlook/pair/info',
      'POST /api/v1/auth/outlook/pair/confirm',
      'POST /api/v1/auth/outlook/pair/deny',
    ]);
    expect(jsonDecode(requests[1].body), {'code': 'ABCD-EFGH'});
    status = 404;
    expect(await api.request('ZZZZ-ZZZZ'), isNull);
    expect(await api.confirm('ZZZZ-ZZZZ'), isNull);
  });

  group('OutlookPairCubit', () {
    late _Pair pair;
    late OutlookPairCubit cubit;
    setUp(() {
      pair = _Pair();
      cubit = OutlookPairCubit(pair);
      addTearDown(cubit.close);
    });

    test('подтверждает вход и показывает число', () async {
      await cubit.setCode('abcd');
      await cubit.confirm();
      expect(pair.calls, isEmpty);
      await cubit.setCode('abcdefgh');
      expect(cubit.state.request?.address, '10.0.0.5');
      await cubit.confirm();
      expect((cubit.state.phase, cubit.state.number), (PairPhase.done, '42'));
      await cubit.deny();
      expect(cubit.state.phase, PairPhase.denied);
      expect(cubit.state.number, '');
    });

    test('неизвестный код и сбои', () async {
      pair.found = null;
      await cubit.setCode('abcdefgh');
      expect(cubit.state.error, pairNotFound);
      pair.number = null;
      await cubit.confirm();
      expect(cubit.state.error, pairNotFound);
      pair.number = '';
      await cubit.confirm();
      expect(cubit.state.error, pairFailed);
      pair.failure = const ServerException('Нет связи');
      await cubit.confirm();
      expect(cubit.state.error, 'Нет связи');
      await cubit.deny();
      expect(cubit.state.error, pairDenyFailed);
      expect(cubit.state.phase, PairPhase.input);
    });
  });

  testWidgets(
    'экран проходит от кода до числа',
    (tester) async {
      final cubit = OutlookPairCubit(_Pair());
      addTearDown(cubit.close);
      var done = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: OutlookPairPage(onDone: () => done = true),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'abcdefgh');
      await tester.pumpAndSettle();
      expect(find.text('ABCD-EFGH'), findsWidgets);
      expect(find.text('Устройство: Outlook · Windows'), findsOneWidget);
      expect(find.textContaining('другая сеть'), findsOneWidget);
      await tester.ensureVisible(find.text('Подтвердить вход'));
      await tester.tap(find.text('Подтвердить вход'));
      await tester.pumpAndSettle();
      expect(find.text('42'), findsOneWidget);
      await tester.ensureVisible(find.text('Готово'));
      await tester.tap(find.text('Готово'));
      expect(done, isTrue);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
