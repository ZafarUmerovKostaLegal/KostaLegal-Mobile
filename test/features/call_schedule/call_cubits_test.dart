import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/call_schedule/domain/call_models.dart';
import 'package:kosta_legal/features/call_schedule/presentation/bloc/call_files_cubit.dart';
import 'package:kosta_legal/features/call_schedule/presentation/bloc/call_schedule_cubit.dart';

import 'call_test_support.dart';

void main() {
  late FakeCallRepository repository;
  late CallScheduleCubit cubit;

  setUp(() {
    repository = FakeCallRepository();
    cubit = CallScheduleCubit(repository: repository, now: () => callToday);
  });
  tearDown(() => cubit.close());

  test('the month is loaded from the firm calendar', () async {
    await cubit.load();
    expect(repository.calls, ['mailbox', 'events 2026-05-01 2026-06-01 k']);
    expect(cubit.state.events, [later, standup]);
    expect(cubit.state.fileCounts, {'2026-05-14': 1});
    expect(cubit.state.loading, isFalse);

    await cubit.load();
    expect(repository.calls.where((call) => call == 'mailbox'), hasLength(1));
  });

  test('lost file counters do not hide the calls', () async {
    repository.countsFailure = const ServerException('нет');
    await cubit.load();
    expect(cubit.state.events, hasLength(2));
    expect(cubit.state.fileCounts, isEmpty);
    expect(cubit.state.error, isNull);
  });

  test('a failure is shown and the next try clears it', () async {
    repository.failure = const ServerException('Календарь недоступен');
    await cubit.load();
    expect(cubit.state.error, 'Календарь недоступен');
    repository.failure = null;
    await cubit.load();
    expect(cubit.state.error, isNull);
    expect(cubit.state.events, hasLength(2));
  });

  test('a day in the same month does not reload, another month does', () async {
    await cubit.load();
    cubit.select(DateTime(2026, 5, 20, 13));
    await pumpEventQueue();
    expect(cubit.state.selected, DateTime(2026, 5, 20));
    expect(repository.calls, hasLength(2));

    cubit.stepMonth(1);
    expect(cubit.state.events, isEmpty);
    await pumpEventQueue();
    expect(cubit.state.selected, DateTime(2026, 6));
    expect(repository.calls.last, 'events 2026-06-01 2026-07-01 k');

    cubit.stepMonth(-1);
    await pumpEventQueue();
    expect(cubit.state.selected, callToday);
  });

  test('a late answer for the previous month is ignored', () async {
    await cubit.load();
    final gate = repository.gates['2026-06-01'] = Completer();
    cubit.stepMonth(1);
    await pumpEventQueue();
    cubit.stepMonth(-1);
    await pumpEventQueue();
    gate.complete();
    await pumpEventQueue();
    expect(cubit.state.month, DateTime(2026, 5));
    expect(cubit.state.events, hasLength(2));
    expect(cubit.state.loading, isFalse);
  });

  test('another calendar reloads the calls', () async {
    await cubit.load();
    cubit.selectCalendar('k');
    cubit.selectCalendar('b');
    await pumpEventQueue();
    expect(repository.calls.last, 'events 2026-05-01 2026-06-01 b');
    expect(repository.calls, hasLength(3));
  });

  test('a created call opens its day; a refusal is returned', () async {
    await cubit.load();
    final draft = CallDraft(
      subject: 'Новый',
      start: DateTime(2026, 6, 3, 10),
      end: DateTime(2026, 6, 3, 11),
    );
    expect(await cubit.create(draft), isNull);
    expect(repository.created, [(draft, 'k')]);
    expect(cubit.state.selected, DateTime(2026, 6, 3));
    expect(cubit.state.events.single.title, 'Новый');

    repository.failure = const ServerException('Отказ');
    expect(await cubit.create(draft), 'Отказ');
    expect(repository.created, hasLength(1));
  });

  test('day files are listed, added and removed with the counter', () async {
    final counts = <int>[];
    final files = CallFilesCubit(
      repository: repository,
      day: callToday,
      onCount: counts.add,
    );
    addTearDown(files.close);
    await files.load();
    await files.upload((path: '/x', name: 'notes.txt'));
    expect(files.state.files.map((file) => file.id), ['new', 'f1', 'f2']);
    await files.delete(files.state.files.first);
    expect(files.state.files, hasLength(2));
    expect(counts, [2, 3, 2]);
    expect((await files.download(files.state.files.first))?.name, 'agenda.pdf');

    repository.failure = const ServerException('Файл занят');
    await files.delete(files.state.files.first);
    expect(files.state.error, 'Файл занят');
    expect(files.state.files, hasLength(2));
    expect(files.state.busy, isFalse);
    expect(await files.download(files.state.files.first), isNull);
    expect(counts, hasLength(3));
  });
}
