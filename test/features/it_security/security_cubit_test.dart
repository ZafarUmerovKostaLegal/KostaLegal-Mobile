import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/it_security/domain/security_logic.dart';
import 'package:kosta_legal/features/it_security/domain/security_models.dart';
import 'package:kosta_legal/features/it_security/presentation/bloc/security_cubit.dart';

import 'security_test_support.dart';

void main() {
  late FakeSecurity repository;
  late FakeUserStore store;

  setUp(() {
    repository = FakeSecurity();
    store = FakeUserStore();
  });

  SecurityCubit create() {
    final cubit = SecurityCubit(repository: repository, userStore: store);
    addTearDown(cubit.close);
    return cubit;
  }

  test('loads the journal and limits, storage waits', () async {
    final cubit = create();
    await cubit.load();
    expect(cubit.state.journal, journal);
    expect(cubit.state.limits.data?.length, 2);
    expect(repository.calls, isNot(contains('storage')));
  });

  test('one failure does not hide the other part', () async {
    repository.broken.add('limits');
    final cubit = create();
    await cubit.load();
    expect(cubit.state.limits.error, 'Сбой: limits');
    expect(cubit.state.journal, isNotEmpty);
  });

  test('a quiet refresh keeps rows when it fails and recovers', () async {
    final cubit = create();
    await cubit.load();
    repository.broken.add('events');
    final states = <SecurityState>[];
    final subscription = cubit.stream.listen(states.add);
    await cubit.loadEvents(quiet: true);
    await pumpEventQueue();
    expect(states.map((state) => state.events.loading), [false]);
    expect(cubit.state.journal, journal);
    expect(cubit.state.events.error, isNotNull);
    repository.broken.clear();
    await cubit.loadEvents(quiet: true);
    expect(cubit.state.events.error, isNull);
    await subscription.cancel();
  });

  test('restores a known user and forgets an unknown one', () async {
    store.value = petr.id;
    final known = create();
    await known.load();
    expect(known.state.user, petr);

    store.value = 'нет|такого';
    final unknown = create();
    await unknown.load();
    expect(unknown.state.filter.userId, isNull);
  });

  test('a chosen user survives leaving the feed', () async {
    final cubit = create();
    await cubit.load();
    cubit.apply(GuardFilter(userId: petr.id));
    expect(store.value, petr.id);
    repository.rows = journal.sublist(0, 2);
    await cubit.loadEvents(quiet: true);
    expect(cubit.state.filter.userId, petr.id);
  });

  test('saves, replaces and clears limits', () async {
    final cubit = create();
    await cubit.load();
    expect(await cubit.saveLimit(ivan, 50), isNull);
    expect(userLimit(cubit.state.limits.data!, ivan), 50);
    expect(await cubit.saveLimit(null, null), isNull);
    expect(sharedLimit(cubit.state.limits.data!), isNull);
    expect(repository.saved.last, const GuardLimit(megabytes: null));
    repository.broken.add('save');
    expect(await cubit.saveLimit(ivan, 1), isNotNull);
    expect(userLimit(cubit.state.limits.data!, ivan), 50);
  });

  test('deleting reloads the storage and the journal', () async {
    final cubit = create();
    await cubit.load();
    await cubit.loadStorage();
    repository.calls.clear();
    expect(await cubit.deleteFiles([storedCopies.first]), isNull);
    expect(cubit.state.storage.data!.files, [storedCopies.last]);
    expect(repository.calls, ['delete [$firstId]', 'storage', 'events']);
    repository.broken.add('delete');
    expect(await cubit.deleteFiles([storedCopies.last]), contains('Сбой'));
    expect(cubit.state.storage.data!.files, hasLength(1));
  });

  test('closing during load is safe', () async {
    repository.gate = Completer();
    final cubit = SecurityCubit(repository: repository, userStore: store);
    final load = cubit.load();
    await cubit.close();
    repository.gate!.complete();
    await load;
  });
}
