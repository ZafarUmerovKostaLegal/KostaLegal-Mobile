import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket_partner.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket_write.dart';
import 'package:kosta_legal/features/tickets/domain/repositories/tickets_repository.dart';
import 'package:kosta_legal/features/tickets/domain/use_cases/ticket_workflows.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/ticket_detail_bloc.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/tickets_list_bloc.dart';

const sample = Ticket(
  id: 5,
  uuid: 'sample',
  theme: 'Printer',
  description: 'Paper jam',
  status: 'new',
  createdByUserId: 7,
  category: 'Техника',
  priority: 'medium',
  isArchived: false,
);
const created = Ticket(
  id: 6,
  uuid: 'created',
  theme: 'Network',
  description: 'Offline',
  status: 'new',
  createdByUserId: 7,
  category: 'Общее',
  priority: 'medium',
  isArchived: false,
);
const draft = CreateTicketInput(
  theme: ' Network ',
  description: ' Offline ',
  category: ' ',
  priority: '',
  attachmentPath: 'picked.pdf',
  attachmentFileName: 'report.pdf',
);

class FakeTickets implements TicketsRepository {
  CreateTicketInput? createdInput;
  final updates = <(String, UpdateTicketInput)>[];
  Future<List<Ticket>> Function()? listing;
  Future<Ticket> Function()? creating;
  Future<Ticket> Function(UpdateTicketInput)? updating;
  Future<TicketComment> Function(String)? commenting;
  Ticket current = sample;
  int listings = 0;
  final decisions = <String>[];
  Object? decisionError;

  Future<Ticket> _decided(String call, Ticket ticket) async {
    decisions.add(call);
    if (decisionError case final error?) throw error;
    return current = ticket;
  }

  @override
  Future<Ticket> submitForApproval(String uuid, int partnerId) => _decided(
    'submit $uuid $partnerId',
    current.copyWith(status: 'На согласовании', partnerUserId: partnerId),
  );

  @override
  Future<Ticket> approve(String uuid) =>
      _decided('approve $uuid', current.copyWith(status: 'В работе'));

  @override
  Future<Ticket> reject(String uuid, String comment) => _decided(
    'reject $uuid $comment',
    current.copyWith(status: 'Открыт', rejectionComment: comment),
  );

  @override
  Future<List<TicketPartner>> getPartners() async => const [
    TicketPartner(id: 3, name: 'Яна', email: 'yana@example.test'),
    TicketPartner(id: 2, name: 'Борис'),
  ];

  @override
  Future<Uint8List> attachment(String path) async =>
      Uint8List.fromList('Содержимое'.codeUnits);

  @override
  Future<Ticket> createTicket(CreateTicketInput input) async {
    createdInput = input;
    return creating == null ? created : await creating!();
  }

  @override
  Future<Ticket> updateTicket(String uuid, UpdateTicketInput input) async {
    updates.add((uuid, input));
    if (updating != null) return updating!(input);
    return sample.copyWith(theme: input.theme, status: input.status);
  }

  @override
  Future<List<Ticket>> getTickets({String? status, String? priority}) async {
    listings++;
    return listing == null ? [sample] : await listing!();
  }

  @override
  Future<Ticket> getTicket(String uuid) async => current;

  @override
  Future<List<TicketComment>> getComments(String uuid) async => [];

  @override
  Future<TicketComment> addComment(String uuid, String content) async =>
      commenting!(content);

  @override
  Future<List<TicketLookupItem>> getStatuses() async => [
    const TicketLookupItem(value: 'new', label: 'Новый'),
  ];

  @override
  Future<List<TicketLookupItem>> getPriorities() async => [
    const TicketLookupItem(value: 'medium', label: 'Средний'),
  ];

  @override
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds) async => {
    for (final id in userIds) id: 'User $id',
  };
}

void main() {
  test('write rules trim only intended fields and skip a no-op edit', () async {
    final repo = FakeTickets();
    final writes = TicketWrites(repo);
    await writes.create(draft, await repo.getPriorities());
    final sent = repo.createdInput!;
    expect(
      (sent.theme, sent.description, sent.category, sent.priority),
      ('Network', 'Offline', 'Общее', 'medium'),
    );
    expect(
      (sent.attachmentPath, sent.attachmentFileName),
      ('picked.pdf', 'report.pdf'),
    );

    await writes.edit(
      'route-uuid',
      sample,
      const UpdateTicketInput(theme: ' Printer '),
    );
    expect(repo.updates, isEmpty);
    await writes.edit(
      'route-uuid',
      sample,
      const UpdateTicketInput(description: '', clearAttachment: true),
    );
    final (uuid, update) = repo.updates.single;
    expect(uuid, 'route-uuid');
    expect(update.description, '');
    expect(update.clearAttachment, isTrue);
    expect(update.theme, isNull);
    await expectLater(
      writes.edit('route-uuid', sample, const UpdateTicketInput(theme: ' ')),
      throwsA(isA<TicketValidationException>()),
    );
    expect(repo.updates, hasLength(1));
  });

  test(
    'list preserves filters through refresh, including repository failure',
    () async {
      final repo = FakeTickets();
      final bloc = TicketsListBloc(repository: repo);
      addTearDown(bloc.close);
      final initial = bloc.stream.firstWhere((s) => s is TicketsListReady);
      bloc.add(const TicketsListStarted(meId: 7));
      await initial;
      final pending = Completer<List<Ticket>>();
      repo.listing = () => pending.future;
      final refreshing = bloc.stream.firstWhere(
        (s) => s is TicketsListReady && s.refreshing,
      );
      bloc.add(const TicketsListRefreshed());
      await refreshing;
      final searched = bloc.stream.firstWhere(
        (s) => s is TicketsListReady && s.searchQuery.isNotEmpty,
      );
      bloc.add(const TicketsListSearchChanged('PAPER'));
      await searched;
      final failed = bloc.stream.firstWhere(
        (s) => s is TicketsListReady && s.errorMessage != null,
      );
      pending.completeError(ServerException('offline'));
      final state = await failed as TicketsListReady;
      expect(state.errorMessage, contains('offline'));
      expect(state.refreshing, isFalse);
      expect(state.visibleTickets, [sample]);
      expect(state.authorName(7), 'User 7');
    },
  );

  test(
    'create completes its own request and does not retry a committed write',
    () async {
      final repo = FakeTickets();
      final bloc = TicketsListBloc(repository: repo);
      addTearDown(bloc.close);
      final initial = bloc.stream.firstWhere((s) => s is TicketsListReady);
      bloc.add(const TicketsListStarted(meId: 7));
      await initial;
      repo.creating = () async => throw ServerException('write failed');
      await expectLater(bloc.create(draft), throwsA(isA<ServerException>()));
      expect((bloc.state as TicketsListReady).creating, isFalse);

      repo.creating = null;
      repo.listing = () async => throw ServerException('refresh failed');
      expect(await bloc.create(draft), 'created');
      final state = bloc.state as TicketsListReady;
      expect(state.tickets.map((ticket) => ticket.uuid), ['created', 'sample']);
      expect(state.errorMessage, contains('refresh failed'));
    },
  );

  test(
    'detail edit and comment preserve one another; failed edit can retry',
    () async {
      final repo = FakeTickets();
      final bloc = TicketDetailBloc(repository: repo);
      addTearDown(bloc.close);
      final initial = bloc.stream.firstWhere((s) => s is TicketDetailReady);
      bloc.add(const TicketDetailStarted(uuid: 'sample', meId: 7));
      expect((await initial as TicketDetailReady).labelFor(7), 'Вы');
      final pending = Completer<Ticket>();
      repo.updating = (_) => pending.future;
      final editing = bloc.edit(const UpdateTicketInput(theme: 'New theme'));
      repo.commenting = (content) async =>
          TicketComment(id: 1, ticketId: 5, userId: 7, content: content);
      final commented = bloc.stream.firstWhere(
        (s) => s is TicketDetailReady && s.comments.isNotEmpty,
      );
      bloc.add(const TicketDetailCommentSubmitted(' text '));
      expect((await commented as TicketDetailReady).saving, isTrue);
      pending.complete(sample.copyWith(theme: 'New theme'));
      await editing;
      final saved = bloc.state as TicketDetailReady;
      expect(saved.comments.single.content, 'text');
      expect(saved.ticket.theme, 'New theme');

      repo.updating = (_) async => throw ServerException('offline');
      await expectLater(
        bloc.edit(const UpdateTicketInput(theme: 'Bad')),
        throwsA(isA<ServerException>()),
      );
      expect((bloc.state as TicketDetailReady).saving, isFalse);
      repo.updating = null;
      await bloc.edit(const UpdateTicketInput(theme: 'Retry'));
      expect((bloc.state as TicketDetailReady).ticket.theme, 'Retry');
    },
  );
}
