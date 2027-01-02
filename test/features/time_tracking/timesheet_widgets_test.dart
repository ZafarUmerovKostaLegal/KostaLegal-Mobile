import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_catalog.dart';
import 'package:kosta_legal/features/time_tracking/domain/timesheet_dates.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_state.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/timesheet_content.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/timesheet_entry_editor_sheet.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/tt_searchable_select.dart';

const _first = TimesheetProjectOption(
  id: 'one',
  name: 'Проект А',
  clientName: 'Клиент 1',
  clientId: 'client',
);
const _second = TimesheetProjectOption(
  id: 'two',
  name: 'Проект Б',
  clientName: 'Клиент 2',
  clientId: 'client',
);

void main() {
  testWidgets('calendar selection reports the actual leap date', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    DateTime? selection;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimesheetContent(
            state: TimesheetReady(
              authUserId: 7,
              anchorDate: DateTime(2024, 2, 1),
              viewMode: TimesheetViewMode.calendar,
              weekEntries: const [],
            ),
            embedded: true,
            searchController: controller,
            billableOnly: false,
            onBillableOnlyChanged: (_) {},
            onSelectDate: (_) {},
            onSelectCalendarDay: (date) => selection = date,
            onShift: (_) {},
            onPickDate: () {},
            onViewChanged: (_) {},
            onRefresh: () async {},
            onAdd: () {},
            onEdit: (_) {},
            onDelete: (_) {},
            onStartTimer: (_) {},
          ),
        ),
      ),
    );
    final feb29 = find.text('29').last;
    await tester.ensureVisible(feb29);
    await tester.tap(feb29);
    expect(selection, DateTime(2024, 2, 29));
    expect(find.text('Сдать неделю'), findsNothing);
  });

  testWidgets(
    'editor rejects missing project and sub-minute time, accepts duration',
    (tester) async {
      await _tallSurface(tester);
      TimesheetEntryDraft? draft;
      await tester.pumpWidget(
        _editorHost(
          onDraft: (result) => draft = result,
          timerAlreadyRunning: true,
          loader: ({required clientId, required projectId}) async =>
              const Right([
                TtTask(
                  id: 'task-a',
                  projectId: 'one',
                  name: 'Задача А',
                  billableByDefault: true,
                  billingMode: 'hourly',
                ),
              ]),
        ),
      );
      await _open(tester);
      await _tapSave(tester);
      expect(find.text('Выберите проект'), findsWidgets);

      await _chooseProject(tester, _first.name);
      await _chooseTask(tester, 'Задача А');
      final duration = find.byKey(const Key('timesheet_duration_field'));
      await tester.enterText(duration, '0:00');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await _enterNotes(tester, 'Подготовка договора');
      await _tapSave(tester);
      expect(find.text('Минимум 1 минута'), findsOneWidget);
      expect(draft, isNull);

      await tester.enterText(duration, '1:15');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await _tapSave(tester);
      expect(draft?.durationSeconds, 4500);
      expect(draft?.workDate, '2024-02-29');
      expect(draft?.projectId, _first.id);
      expect(draft?.taskId, 'task-a');
    },
  );

  for (final (name, timer, duration) in [
    ('time', true, '1:15'),
    ('the timer', false, '0:00'),
  ]) {
    testWidgets('editor requires a five character note to add $name', (
      tester,
    ) async {
      await _tallSurface(tester);
      TimesheetEntryDraft? draft;
      await tester.pumpWidget(
        _editorHost(
          onDraft: (result) => draft = result,
          timerAlreadyRunning: timer,
          loader: ({required clientId, required projectId}) async =>
              const Right([
                TtTask(
                  id: 'task-a',
                  projectId: 'one',
                  name: 'Задача А',
                  billableByDefault: true,
                  billingMode: 'hourly',
                ),
              ]),
        ),
      );
      await _open(tester);
      await _chooseProject(tester, _first.name);
      await _chooseTask(tester, 'Задача А');
      await tester.enterText(
        find.byKey(const Key('timesheet_duration_field')),
        duration,
      );
      await tester.pumpAndSettle();
      for (final notes in ['', '    ', 'абвг', '  абвг  ']) {
        await _enterNotes(tester, notes);
        await _tapSave(tester);
        expect(
          find.text('Заполните примечание — минимум 5 символов'),
          findsOneWidget,
        );
        expect(draft, isNull);
      }
      await _enterNotes(tester, 'абвгд');
      await _tapSave(tester);
      expect(draft?.notes, 'абвгд');
      expect(draft?.startTimer, !timer);
    });
  }

  testWidgets('editor requires a note when editing an entry without one', (
    tester,
  ) async {
    await _tallSurface(tester);
    TimesheetEntryDraft? draft;
    await tester.pumpWidget(
      _editorHost(
        initial: const TimeEntry(
          id: 'entry',
          authUserId: 7,
          workDate: '2024-02-29',
          durationSeconds: 3600,
          isBillable: true,
          projectId: 'one',
          taskId: 'task-a',
          description: 'Задача А',
        ),
        onDraft: (result) => draft = result,
        loader: ({required clientId, required projectId}) async =>
            const Left(NetworkFailure('offline')),
      ),
    );
    await _open(tester);
    await _tapSave(tester);
    expect(
      find.text('Заполните примечание — минимум 5 символов'),
      findsOneWidget,
    );
    expect(draft, isNull);
  });

  testWidgets('editor ignores a stale task response after switching projects', (
    tester,
  ) async {
    await _tallSurface(tester);
    final slow = Completer<Either<Failure, List<TtTask>>>();
    TimesheetEntryDraft? draft;
    await tester.pumpWidget(
      _editorHost(
        onDraft: (result) => draft = result,
        loader: ({required clientId, required projectId}) =>
            projectId == _first.id
            ? slow.future
            : Future.value(
                const Right([
                  TtTask(
                    id: 'new',
                    projectId: 'two',
                    name: 'Новая задача',
                    billableByDefault: false,
                    billingMode: 'hourly',
                  ),
                ]),
              ),
      ),
    );
    await _open(tester);
    await _chooseProject(tester, _first.name, waiting: true);
    await _chooseProject(tester, _second.name, alreadyWaiting: true);
    slow.complete(const Left(NetworkFailure('old task request failed')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Не удалось загрузить задачи'), findsNothing);
    await _chooseTask(tester, 'Новая задача');
    await _enterNotes(tester, 'Подготовка договора');
    await _tapSave(tester);
    expect(draft?.projectId, _second.id);
    expect(draft?.taskId, 'new');
    expect(draft?.taskName, 'Новая задача');
    expect(draft?.isBillable, isFalse);
  });

  testWidgets(
    'editing with unavailable tasks retains the original task and exact time',
    (tester) async {
      await _tallSurface(tester);
      TimesheetEntryDraft? draft;
      await tester.pumpWidget(
        _editorHost(
          initial: const TimeEntry(
            id: 'entry',
            authUserId: 7,
            workDate: '2024-02-29',
            durationSeconds: 61,
            isBillable: true,
            projectId: 'one',
            taskId: 'archived-task',
            description: 'Archived task name\nПодготовка договора',
          ),
          onDraft: (result) => draft = result,
          loader: ({required clientId, required projectId}) async =>
              const Left(NetworkFailure('offline')),
        ),
      );
      await _open(tester);
      expect(
        find.textContaining('Не удалось загрузить задачи'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Обновить'));
      await tester.tap(find.text('Обновить'));
      await tester.pumpAndSettle();
      expect(draft?.taskId, 'archived-task');
      expect(draft?.durationSeconds, 61);
    },
  );
}

Future<void> _enterNotes(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('timesheet_notes_field')), text);
  await tester.pumpAndSettle();
}

Future<void> _tallSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> _tapSave(WidgetTester tester) async {
  final save = find.text('Добавить');
  final update = find.text('Обновить');
  final target = save.evaluate().isNotEmpty ? save : update;
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Widget _editorHost({
  required ValueChanged<TimesheetEntryDraft?> onDraft,
  required TimesheetTaskLoader loader,
  TimeEntry? initial,
  bool timerAlreadyRunning = false,
}) => MaterialApp(
  home: Scaffold(
    body: Builder(
      builder: (context) => FilledButton(
        onPressed: () async => onDraft(
          await showTimesheetEntryEditor(
            context: context,
            projects: const [_first, _second],
            defaultWorkDate: '2024-02-29',
            initial: initial,
            loadTasks: loader,
            timerAlreadyRunning: timerAlreadyRunning,
          ),
        ),
        child: const Text('Editor'),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('Editor'));
  await tester.pumpAndSettle();
}

Future<void> _chooseProject(
  WidgetTester tester,
  String name, {
  bool waiting = false,
  bool alreadyWaiting = false,
}) async {
  final projectSelect = find.byType(TtSearchableSelect<TimesheetProjectOption>);
  await tester.ensureVisible(projectSelect);
  await tester.tap(projectSelect);
  if (alreadyWaiting) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  } else {
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(name).last);
  if (waiting) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  } else {
    await tester.pumpAndSettle();
  }
}

Future<void> _chooseTask(WidgetTester tester, String name) async {
  if (find.text(name).evaluate().length < 2) {
    final taskSelect = find.byType(TtSearchableSelect<TtTask>);
    await tester.ensureVisible(taskSelect);
    await tester.tap(taskSelect);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}
