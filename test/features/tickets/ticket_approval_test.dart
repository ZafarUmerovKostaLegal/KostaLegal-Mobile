import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/tickets/data/tickets_live_client.dart';
import 'package:kosta_legal/features/tickets/data/tickets_remote_data_source.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket_live_event.dart';
import 'package:kosta_legal/features/tickets/domain/repositories/tickets_live.dart';
import 'package:kosta_legal/features/tickets/domain/use_cases/ticket_workflows.dart';
import 'package:kosta_legal/features/tickets/domain/utils/ticket_rules.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/ticket_detail_bloc.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/tickets_list_bloc.dart';
import 'package:kosta_legal/features/tickets/presentation/widgets/ticket_detail_content.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../support/fake_file_device.dart';
import 'ticket_bloc_test.dart' show FakeTickets, sample;

final waiting = sample.copyWith(status: 'На согласовании', partnerUserId: 3);

class _Live implements TicketsLive {
  final controller = StreamController<TicketLiveEvent>.broadcast();

  @override
  Stream<TicketLiveEvent> get events => controller.stream;
}

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

class _Sink extends Fake implements WebSocketSink {
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
}

class _Channel extends Fake implements WebSocketChannel {
  final frames = StreamController<Object?>();

  @override
  Stream<dynamic> get stream => frames.stream;

  @override
  Future<void> get ready async {}

  @override
  WebSocketSink get sink => _Sink();
}

Future<TicketDetailBloc> _ready(
  FakeTickets repo, {
  int me = 7,
  String? role,
  TicketsLive? live,
}) async {
  final bloc = TicketDetailBloc(
    repository: repo,
    live: live,
    syncDelay: Duration.zero,
  );
  final loaded = bloc.stream.firstWhere((s) => s is TicketDetailReady);
  bloc.add(TicketDetailStarted(uuid: 'sample', meId: me, role: role));
  await loaded;
  return bloc;
}

void main() {
  group('rules', () {
    test('only the chosen partner decides and only while it waits', () {
      expect(canDecideTicket(waiting, 3), isTrue);
      expect(canDecideTicket(waiting, 7), isFalse);
      expect(canDecideTicket(waiting.copyWith(status: 'Открыт'), 3), isFalse);
      expect(canDecideTicket(sample.copyWith(status: 'approval'), 3), isFalse);
    });

    test('an old refusal is hidden while a new decision is awaited', () {
      final refused = waiting.copyWith(rejectionComment: ' Дорого ');
      expect(visibleRejection(refused), '');
      expect(visibleRejection(refused.copyWith(status: 'Открыт')), 'Дорого');
    });

    test('partners are sorted and searched by name and email', () async {
      final partners = await TicketApprovals(FakeTickets()).partners();
      expect(partners.map((p) => p.name), ['Борис', 'Яна']);
      expect(partners.last.matches('YANA@'), isTrue);
      expect(partners.first.matches('яна'), isFalse);
    });

    test('a refusal without a reason never reaches the server', () async {
      final repo = FakeTickets();
      await expectLater(
        TicketApprovals(repo).reject('sample', '  '),
        throwsA(isA<TicketValidationException>()),
      );
      expect(repo.decisions, isEmpty);
      await TicketApprovals(repo).reject('sample', ' Нет бюджета ');
      expect(repo.decisions, ['reject sample Нет бюджета']);
    });
  });

  group('data', () {
    test('decisions, partners and files follow the server contract', () async {
      final requests = <http.Request>[];
      final remote = TicketsRemoteDataSourceImpl(
        apiClient: ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://example.test',
          httpClient: MockClient((request) async {
            requests.add(request);
            final path = request.url.path;
            if (path.contains('/attachments/'))
              return http.Response('abc', 200);
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(
                  path.endsWith('/partners')
                      ? {
                          'items': [
                            {'id': 3, 'display_name': 'Яна', 'email': 'y@e.t'},
                            {'id': 4, 'email': 'b@e.t'},
                            {'id': 0},
                          ],
                        }
                      : {
                          'id': 5,
                          'uuid': 'u',
                          'theme': 'Printer',
                          'status': 'На согласовании',
                          'created_by_user_id': 7,
                          'partner_user_id': 3,
                          'rejection_comment': null,
                        },
                ),
              ),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        ),
      );
      final sent = await remote.submitForApproval('u', 3);
      expect(sent.partnerUserId, 3);
      expect(sent.rejectionComment, '');
      await remote.approve('u');
      await remote.reject('u', 'Нет');
      final partners = await remote.fetchPartners();
      expect(partners.map((p) => p.name), ['Яна', 'b@e.t']);
      expect(await remote.fetchAttachment('tickets/a b.pdf'), 'abc'.codeUnits);
      expect(requests.map((r) => '${r.method} ${r.url.path}'), [
        'POST /api/v1/tickets/u/submit-approval',
        'POST /api/v1/tickets/u/approve',
        'POST /api/v1/tickets/u/reject',
        'GET /api/v1/users/partners',
        'GET /api/v1/tickets/attachments/a%20b.pdf',
      ]);
      expect(jsonDecode(requests[0].body), {'partnerUserId': 3});
      expect(jsonDecode(requests[2].body), {'comment': 'Нет'});
    });

    test('the list is read page by page to the end', () async {
      final skips = <String?>[];
      final remote = TicketsRemoteDataSourceImpl(
        apiClient: ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://example.test',
          httpClient: MockClient((request) async {
            final skip = request.url.queryParameters['skip'];
            skips.add(skip);
            return http.Response(
              jsonEncode([
                for (var i = 0; i < (skip == '0' ? 200 : 3); i++)
                  {'id': i, 'uuid': '$skip-$i'},
              ]),
              200,
            );
          }),
        ),
      );
      expect(await remote.fetchTickets(), hasLength(203));
      expect(skips, ['0', '200']);
    });

    test('live events open one socket and report a reconnect', () async {
      final uris = <Uri>[];
      final channels = <_Channel>[];
      final live = TicketsLiveClient(
        readAccessToken: () async => 'abc',
        gateway: () => Uri.parse('https://example.test'),
        openChannel: (uri) {
          uris.add(uri);
          channels.add(_Channel());
          return channels.last;
        },
      );
      expect(uris, isEmpty);
      final events = <TicketLiveEvent>[];
      final subscription = live.events.listen(events.add);
      await pumpEventQueue();
      expect(
        uris.single.toString(),
        'wss://example.test/api/v1/tickets/ws/tickets?token=abc',
      );
      channels.single.frames
        ..add('oops')
        ..add('{"request_id":"1","result":[]}')
        ..add('{"push":true,"event":"other","ticket_uuid":"x"}')
        ..add('{"push":true,"event":"comment_added","ticket_uuid":"u"}')
        ..add('{"push":true,"event":"ticket_updated"}');
      await pumpEventQueue();
      expect(events, const [TicketLiveEvent('u'), TicketLiveEvent.resync()]);
      expect(events.first.touches('x'), isFalse);
      expect(events.last.touches('x'), isTrue);

      await channels.single.frames.close();
      await Future<void>.delayed(const Duration(milliseconds: 2200));
      expect(channels, hasLength(2));
      expect(events, hasLength(3));
      await subscription.cancel();
    });
  });

  group('bloc', () {
    test('sending, approving and refusing replace the ticket', () async {
      final repo = FakeTickets();
      final bloc = await _ready(repo);
      addTearDown(bloc.close);
      await bloc.submitForApproval(3);
      var state = bloc.state as TicketDetailReady;
      expect(state.ticket.partnerUserId, 3);
      expect(state.displayNames[3], 'User 3');
      expect(state.deciding, isFalse);
      await bloc.reject('Дорого');
      state = bloc.state as TicketDetailReady;
      expect(visibleRejection(state.ticket), 'Дорого');
      await bloc.approve();
      expect((bloc.state as TicketDetailReady).ticket.status, 'В работе');

      repo.decisionError = StateError('offline');
      await expectLater(bloc.approve(), throwsStateError);
      expect((bloc.state as TicketDetailReady).deciding, isFalse);
    });

    test('live events refresh only the open ticket and stay quiet', () async {
      final repo = FakeTickets();
      final live = _Live();
      final bloc = await _ready(repo, live: live);
      addTearDown(bloc.close);
      repo.current = waiting;
      live.controller.add(const TicketLiveEvent('other'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as TicketDetailReady).ticket, sample);
      live.controller.add(const TicketLiveEvent('sample'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as TicketDetailReady).ticket, waiting);
    });

    test('a burst of events reloads the list once', () async {
      final repo = FakeTickets();
      final live = _Live();
      final bloc = TicketsListBloc(
        repository: repo,
        live: live,
        syncDelay: const Duration(milliseconds: 10),
      );
      addTearDown(bloc.close);
      final loaded = bloc.stream.firstWhere((s) => s is TicketsListReady);
      bloc.add(const TicketsListStarted(meId: 7));
      await loaded;
      repo.listing = () async => [sample, waiting];
      for (var i = 0; i < 5; i++) {
        live.controller.add(TicketLiveEvent('$i'));
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(repo.listings, 2);
      expect((bloc.state as TicketsListReady).tickets, hasLength(2));

      repo.listing = () async => throw StateError('offline');
      live.controller.add(const TicketLiveEvent.resync());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect((bloc.state as TicketsListReady).errorMessage, isNull);
    });
  });

  group('screen', () {
    Future<void> pump(
      WidgetTester tester,
      FakeTickets repo,
      TicketDetailReady ready,
      FakeFileDevice device,
    ) async {
      final bloc = _Fixed(repo, ready);
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocBuilder<TicketDetailBloc, TicketDetailState>(
              bloc: bloc,
              builder: (_, state) => TicketDetailContent(
                ready: state as TicketDetailReady,
                pickAttachment: () async => null,
                onSave: (_) async {},
                onStatusChanged: (_) {},
                onComment: (_) {},
                onRefresh: () async {},
                device: device,
                actions: TicketDetailActions(
                  partners: bloc.partners,
                  submit: bloc.submitForApproval,
                  approve: bloc.approve,
                  reject: bloc.reject,
                  attachment: (_) async =>
                      Uint8List.fromList(utf8.encode('Текст акта')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
    }

    TicketDetailReady ready(Ticket ticket, {int me = 7}) => TicketDetailReady(
      uuid: ticket.uuid,
      meId: me,
      role: null,
      ticket: ticket,
      comments: const [],
      statuses: const [
        TicketLookupItem(value: 'new', label: 'Открыт'),
        TicketLookupItem(value: 'На согласовании', label: 'На согласовании'),
      ],
      priorities: const [],
      displayNames: const {3: 'Яна'},
    );

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    final platforms = TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    });

    testWidgets('the author picks a partner', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      addTearDown(tester.view.reset);
      final repo = FakeTickets();
      await pump(tester, repo, ready(sample), FakeFileDevice());
      await tester.tap(find.text('Открыт').last);
      await settle(tester);
      await tester.tap(find.text('На согласовании').last);
      await settle(tester);
      expect(find.text('Отправить на согласование'), findsOneWidget);
      await tester.tap(find.text('Яна'));
      await settle(tester);
      expect(repo.decisions, ['submit sample 3']);
      expect(find.text('Заявка ожидает решения партнёра: Яна'), findsOneWidget);
      expect(find.text('Согласовать'), findsNothing);
    }, variant: platforms);

    testWidgets('the partner refuses with a reason after a failure', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 3200);
      addTearDown(tester.view.reset);
      final repo = FakeTickets()
        ..current = waiting
        ..decisionError = StateError('offline');
      await pump(tester, repo, ready(waiting, me: 3), FakeFileDevice());
      await tester.tap(find.text('Отклонить'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).last, 'Дорого');
      await tester.pump();
      await tester.tap(find.text('Отклонить').last);
      await settle(tester);
      expect(repo.decisions, ['reject sample Дорого']);
      expect(find.text('Дорого'), findsOneWidget);
      repo.decisionError = null;
      await tester.tap(find.text('Отклонить').last);
      await settle(tester);
      expect(find.text('Причина отказа'), findsOneWidget);
      expect(find.text('Дорого'), findsOneWidget);
    }, variant: platforms);

    testWidgets('the partner approves', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      addTearDown(tester.view.reset);
      final repo = FakeTickets()..current = waiting;
      await pump(tester, repo, ready(waiting, me: 3), FakeFileDevice());
      await tester.tap(find.text('Согласовать'));
      await settle(tester);
      expect(repo.decisions, ['approve sample']);
      expect(find.text('Согласование'), findsNothing);
    }, variant: platforms);

    testWidgets('an attachment opens in the app and is saved', (tester) async {
      tester.view.physicalSize = const Size(1080, 3200);
      addTearDown(tester.view.reset);
      final device = FakeFileDevice();
      const ticket = Ticket(
        id: 5,
        uuid: 'sample',
        theme: 'Printer',
        description: '',
        status: 'new',
        createdByUserId: 7,
        category: 'Техника',
        priority: 'medium',
        isArchived: false,
        attachmentPath: 'tickets/act.txt',
      );
      await pump(tester, FakeTickets(), ready(ticket), device);
      await tester.tap(find.byTooltip('Скачать'));
      await settle(tester);
      expect(device.saved, ['act.txt']);
      await tester.tap(find.text('act.txt'));
      await settle(tester);
      expect(find.text('Текст акта'), findsOneWidget);
      await tester.tap(find.byTooltip('Скачать'));
      await settle(tester);
      expect(device.saved, hasLength(2));
    }, variant: platforms);
  });
}

class _Fixed extends TicketDetailBloc {
  _Fixed(FakeTickets repo, TicketDetailReady ready) : super(repository: repo) {
    emit(ready);
  }
}
