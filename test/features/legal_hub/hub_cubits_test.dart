import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_layout.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_logic.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_models.dart';
import 'package:kosta_legal/features/legal_hub/presentation/bloc/hub_cubit.dart';
import 'package:kosta_legal/features/legal_hub/presentation/bloc/hub_day_cubit.dart';
import 'package:kosta_legal/features/legal_hub/presentation/bloc/hub_task_cubit.dart';

import 'hub_test_support.dart';

void main() {
  late FakeHubRepository repository;

  setUp(() => repository = FakeHubRepository());

  group('board', () {
    late StreamController<void> changes;
    late HubCubit cubit;

    setUp(() {
      changes = StreamController.broadcast();
      cubit = HubCubit(
        repository: repository,
        user: hubUser(),
        changes: changes.stream,
        delay: const Duration(milliseconds: 10),
      );
      addTearDown(cubit.close);
      addTearDown(changes.close);
    });

    test('tasks survive a failed refresh and a failed team', () async {
      repository
        ..add(hubTask('a'))
        ..teamProblem = hubOffline;
      await cubit.load();
      await pumpEventQueue();
      expect(cubit.state.tasks, hasLength(1));
      expect(cubit.state.stats.totals.open, 12);
      expect(cubit.state.teamError, 'Нет связи');
      expect(cubit.state.error, isNull);

      repository
        ..problem = hubOffline
        ..teamProblem = null;
      await cubit.load();
      await pumpEventQueue();
      expect(cubit.state.error, 'Нет связи');
      expect(cubit.state.tasks, hasLength(1));
      expect(cubit.state.teamError, isNull);
    });

    test('folders and columns are saved, a failure brings them back', () async {
      const layout = HubLayout(
        folders: [HubFolder(id: 'f1', name: 'Суды')],
      );
      final columns = <HubColumn>[...hubColumns, (id: 'c-1', label: 'Суд')];
      await cubit.load();
      await pumpEventQueue();
      expect(await cubit.saveLayout(layout), isNull);
      expect(await cubit.saveColumns(columns), isNull);
      expect(repository.layoutRow, layout);
      expect(cubit.state.columns, columns);
      repository.problem = hubOffline;
      expect(await cubit.saveLayout(const HubLayout()), 'Нет связи');
      expect(await cubit.saveColumns(hubColumns), 'Нет связи');
      expect(cubit.state.layout, layout);
      expect(cubit.state.columns, columns);
    });

    test('settings that did not load are never overwritten', () async {
      repository.boardProblem = hubOffline;
      await cubit.load();
      await pumpEventQueue();
      expect(await cubit.saveLayout(const HubLayout()), hubBoardNotReady);
      expect(await cubit.saveColumns(hubColumns), hubBoardNotReady);
      expect(repository.calls, isEmpty);
    });

    test('a burst of live changes causes one refresh', () async {
      for (var i = 0; i < 5; i++) {
        changes.add(null);
      }
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(repository.loads, 1);
    });

    test('a created or changed task is shown at once', () async {
      final result = await cubit.create(
        const HubDraft(title: 'Новая', assignees: [me]),
      );
      expect(result.task?.id, 'new');
      expect(cubit.state.tasks.single.title, 'Новая');
      cubit.put(hubTask('new', column: 'progress'));
      expect(cubit.state.tasks.single.boardColumn, 'progress');

      repository.problem = hubOffline;
      final failed = await cubit.create(
        const HubDraft(title: 'Ещё', assignees: [me]),
      );
      expect(failed.error, 'Нет связи');
      expect(cubit.state.tasks, hasLength(1));
    });

    test('access changes reload the teams', () async {
      final team = repository.teamRows.single;
      expect(await cubit.grant(team, guest, DateTime(2026, 3, 9)), isNull);
      const grant = HubGrant(id: 'g', person: guest);
      expect(await cubit.revoke(team, grant), isNull);
      expect(repository.calls, ['grant t1 30 2026-03-09', 'revoke t1 g']);
      expect(repository.loads, 2);
    });
  });

  group('task', () {
    late List<HubTask> changed;
    late HubTaskCubit cubit;

    setUp(() {
      changed = [];
      repository.add(
        hubTask('a'),
        actions: {HubAction.take, HubAction.reassign},
      );
      cubit = HubTaskCubit(
        repository: repository,
        task: hubTask('a'),
        onChanged: changed.add,
      );
      addTearDown(cubit.close);
    });

    test('actions replace the allowed set, other calls keep it', () async {
      await cubit.load();
      expect(cubit.state.actions, contains(HubAction.take));
      expect((await cubit.comment('Да', const [])).error, isNull);
      expect(cubit.state.actions, contains(HubAction.take));
      expect(cubit.state.detail.comments, hasLength(1));

      expect(await cubit.act(HubAction.take), isNull);
      expect(cubit.state.actions, {HubAction.submit, HubAction.reassign});
      expect(changed.last.boardColumn, 'progress');
      expect(cubit.state.busy, isNull);
    });

    test('files follow their comment', () async {
      const files = [(path: '/a', name: 'a.pdf', size: 1)];
      await cubit.comment('Да', files);
      expect(repository.calls, ['comment Да', 'upload 1 "" "c1"']);

      repository.uploadProblem = hubOffline;
      final failed = await cubit.comment('Ещё', files);
      expect(failed.sent, isTrue);
      expect(
        failed.error,
        'Сообщение отправлено, но файлы не добавлены. Нет связи',
      );

      repository.problem = hubOffline;
      expect(await cubit.comment('Нет', files), (
        sent: false,
        error: 'Нет связи',
      ));
    });

    test('a refused action refreshes the task', () async {
      await cubit.load();
      repository.problem = hubOffline;
      expect(await cubit.act(HubAction.take), 'Нет связи');
      expect(cubit.state.busy, isNull);
      await pumpEventQueue();
      expect(cubit.state.error, 'Нет связи');
      expect(changed, isEmpty);
    });

    test('edits, the checklist and files', () async {
      await cubit.load();
      expect(await cubit.patch(const HubMovePatch('hold')), isNull);
      expect(cubit.state.task.boardColumn, 'hold');
      await cubit.addCheck('Пункт');
      await cubit.toggleCheck(cubit.state.detail.checks.single);
      expect(cubit.state.detail.checks.single.done, isTrue);
      await cubit.renameCheck(cubit.state.detail.checks.single, 'Другой');
      expect(cubit.state.detail.checks.single.label, 'Другой');
      await cubit.addNote(cubit.state.detail.checks.single, 'Заметка');
      final check = cubit.state.detail.checks.single;
      expect(check.notes.single.text, 'Заметка');
      await cubit.deleteNote(check, check.notes.single);
      expect(cubit.state.detail.checks.single.notes, isEmpty);
      await cubit.deleteCheck(check);
      expect(cubit.state.detail.checks, isEmpty);

      await cubit.upload(const [(path: '/a', name: 'a.pdf', size: 1)]);
      final file = cubit.state.detail.files.single;
      expect((await cubit.open(file)).content?.name, 'a.pdf');
      expect(await cubit.deleteFile(file), isNull);
      expect(cubit.state.detail.files, isEmpty);
    });

    test('closing during a request is safe', () async {
      final pending = cubit.act(HubAction.take);
      await cubit.close();
      expect(await pending, isNull);
      expect(changed, hasLength(1));
      expect(await cubit.remind(), isNull);
    });
  });

  test('a day never goes past today and keeps the last request', () async {
    repository.dayResult = (
      people: const [
        HubDayPerson(id: 1),
        HubDayPerson(id: 2, entries: [HubTimeEntry(id: 't', hours: 1)]),
      ],
      timeDenied: true,
    );
    final cubit = HubDayCubit(
      repository: repository,
      today: DateTime(2026, 3, 1, 15),
    );
    addTearDown(cubit.close);
    await cubit.load();
    expect(cubit.state.people.first.id, 2);
    expect(cubit.state.timeDenied, isTrue);
    cubit.shift(1);
    expect(cubit.state.day, DateTime(2026, 3));
    cubit.shift(-1);
    expect(cubit.state.day, DateTime(2026, 2, 28));
    expect(cubit.state.people, isEmpty);
    await pumpEventQueue();
    expect(repository.calls, ['day 2026-03-01', 'day 2026-02-28']);

    repository.problem = hubOffline;
    await cubit.load();
    expect(cubit.state.error, 'Нет связи');
  });
}
