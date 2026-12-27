import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_logic.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_models.dart';
import 'package:kosta_legal/features/correspondence/presentation/bloc/corr_card_cubit.dart';
import 'package:kosta_legal/features/correspondence/presentation/bloc/corr_list_cubit.dart';

import 'corr_test_support.dart';

const _draft = CorrDraft(counterparty: 'A', subject: 'B', partner: partner);

void main() {
  late FakeCorrRepository repository;

  setUp(() => repository = FakeCorrRepository());

  CorrListCubit list({User? user, Stream<void>? changes}) {
    final cubit = CorrListCubit(
      repository: repository,
      user: user ?? partnerUser,
      changes: changes ?? const Stream.empty(),
      searchDelay: Duration.zero,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  test('pages are added until the end without repeats', () async {
    repository.documents = [for (var i = 0; i < 25; i++) corrDoc('$i')];
    final cubit = list();
    await cubit.load();
    expect(cubit.state.items, hasLength(20));
    expect(cubit.state.hasMore, isTrue);
    repository.documents = [corrDoc('extra'), ...repository.documents];
    await cubit.loadMore();
    expect(cubit.state.items, hasLength(25));
    expect({for (final doc in cubit.state.items) doc.id}, hasLength(25));

    repository
      ..documents = [for (var i = 0; i < 20; i++) corrDoc('$i')]
      ..total = 99;
    await cubit.load();
    await cubit.loadMore();
    expect(cubit.state.hasMore, isFalse);
  });

  test('a failed page keeps the list and can be repeated', () async {
    repository.documents = [for (var i = 0; i < 25; i++) corrDoc('$i')];
    final cubit = list();
    await cubit.load();
    repository.failures['list'] = const NetworkException();
    await cubit.loadMore();
    expect(cubit.state.items, hasLength(20));
    expect(cubit.state.error, 'Нет подключения к сети');
    repository.failures.clear();
    await cubit.retry();
    expect(cubit.state.items, hasLength(25));
    expect(cubit.state.error, isNull);
  });

  test('the late answer of a previous tab is dropped', () async {
    final gate = Completer<void>();
    repository
      ..documents = [
        corrDoc('in'),
        corrDoc('out', direction: CorrDirection.outgoing),
      ]
      ..gates['list'] = gate.future;
    final cubit = list();
    final first = cubit.load();
    await pumpEventQueue();
    repository.gates.clear();
    cubit.selectDirection(CorrDirection.outgoing);
    await pumpEventQueue();
    gate.complete();
    await first;
    expect(cubit.state.items.single.id, 'out');
  });

  test('a direction with waiting letters opens on them', () async {
    repository.counters = const CorrStats(outgoingPending: 2);
    final cubit = list();
    await cubit.load();
    cubit.selectDirection(CorrDirection.outgoing);
    await pumpEventQueue();
    expect(cubit.state.tab, CorrTab.attention);
    expect(repository.queries.last['status'], 'pending_review');
    cubit.selectDirection(CorrDirection.incoming);
    await pumpEventQueue();
    expect(cubit.state.tab, CorrTab.all);
  });

  test('counters are asked only for partners and may fail', () async {
    final employee = list(user: authorUser);
    await employee.load();
    expect(repository.calls, ['list']);
    repository.failures['stats'] = const ServerException();
    final cubit = list();
    await cubit.load();
    await pumpEventQueue();
    expect(cubit.state.error, isNull);
  });

  test('search, filter and notifications reload the list', () async {
    final changes = StreamController<void>();
    addTearDown(changes.close);
    final cubit = list(changes: changes.stream);
    await cubit.load();
    cubit
      ..setSearch('и')
      ..setSearch(' иск ');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(repository.queries, hasLength(2));
    expect(repository.queries.last['q'], 'иск');
    cubit.setFilter(const CorrFilter(types: {CorrDocType.act}));
    await pumpEventQueue();
    expect(repository.queries.last['docType'], 'act');
    changes.add(null);
    await pumpEventQueue();
    expect(repository.queries, hasLength(4));
  });

  test('a letter for review is created and sent', () async {
    final cubit = list();
    final result = await cubit.create(_draft, CorrFormKind.review);
    expect(repository.calls.take(2), ['draft', 'submit new 5']);
    expect(result.document?.status, CorrStatus.pendingReview);
    expect(result.error, isNull);
    await pumpEventQueue();
    expect(cubit.state.direction, CorrDirection.outgoing);
    expect(cubit.state.items.single.id, 'new');
  });

  test('a draft that could not be sent is not lost', () async {
    repository.failures['submit'] = const ServerException('Партнёр недоступен');
    final result = await list().create(_draft, CorrFormKind.review);
    expect(result.document?.status, CorrStatus.draft);
    expect(result.error, 'Партнёр недоступен');
    repository.failures['incoming'] = const ServerException('Мимо');
    expect(await list().create(_draft, CorrFormKind.incoming), (
      document: null,
      error: 'Мимо',
    ));
  });

  test('archive and delete refresh the list or explain the refusal', () async {
    final doc = corrDoc('a');
    repository.documents = [doc, corrDoc('b')];
    final cubit = list();
    await cubit.load();
    expect(await cubit.archive(doc), isNull);
    await pumpEventQueue();
    expect(cubit.state.items.single.id, 'b');
    repository.failures['delete'] = const ServerException('Нельзя');
    expect(await cubit.delete(corrDoc('b')), 'Нельзя');
    expect(cubit.state.items, hasLength(1));
  });

  group('card', () {
    late int changed;

    CorrCardCubit card(CorrDocument doc) {
      changed = 0;
      repository.documents = [doc];
      final cubit = CorrCardCubit(
        repository: repository,
        document: doc,
        onChanged: () => changed++,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('comments and the document load apart', () async {
      final cubit = card(corrDoc('a'));
      repository.failures['comments'] = const NetworkException();
      await cubit.load();
      expect(cubit.state.error, isNull);
      expect(cubit.state.commentsError, isNotNull);
      repository.failures.clear();
      await cubit.loadComments();
      expect(cubit.state.commentsError, isNull);
    });

    test('actions change the document and tell the list', () async {
      final cubit = card(
        corrDoc(
          'a',
          direction: CorrDirection.outgoing,
          status: CorrStatus.pendingReview,
        ),
      );
      expect(await cubit.approve(), isNull);
      expect(cubit.state.document.status, CorrStatus.awaitingSignature);
      const file = (path: '/s', name: 's.pdf', size: 1);
      expect(await cubit.sign(file), isNull);
      expect(cubit.state.document.status, CorrStatus.done);
      expect(await cubit.comment(' Готово '), isNull);
      expect(cubit.state.comments.single.text, 'Готово');
      expect(changed, 3);
      expect(cubit.state.busy, isFalse);

      repository.failures['reject'] = const ServerException('Поздно');
      expect(await cubit.reject('x'), 'Поздно');
      expect(changed, 3);
      expect(cubit.state.busy, isFalse);
    });

    test('a second press does nothing while the first works', () async {
      final cubit = card(corrDoc('a'));
      final gate = Completer<void>();
      repository.gates['acknowledge'] = gate.future;
      final first = cubit.acknowledge();
      await cubit.acknowledge();
      expect((await cubit.open(letterFile, preview: true)).content, isNull);
      gate.complete();
      await first;
      expect(repository.calls, ['acknowledge a']);
    });

    test('a file opens or explains why not', () async {
      final cubit = card(corrDoc('a'));
      final states = <String?>[];
      final sub = cubit.stream.listen((state) => states.add(state.fileId));
      addTearDown(sub.cancel);
      final opened = await cubit.open(letterFile, preview: true);
      await pumpEventQueue();
      expect(opened.content, isNotNull);
      expect(states, ['f1', null]);
      repository.failures['download'] = const ServerException('Нет файла');
      final failed = await cubit.open(letterFile, preview: false);
      expect(failed.error, 'Нет файла');
      expect(cubit.state.busy, isFalse);
    });
  });
}
