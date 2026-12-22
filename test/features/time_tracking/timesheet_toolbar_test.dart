import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/timesheet_dates.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_state.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/timesheet_content.dart';

TimeEntry _entry(String id, String project, {bool billable = true}) =>
    TimeEntry(
      id: id,
      authUserId: 7,
      workDate: '2024-02-28',
      durationSeconds: 3600,
      isBillable: billable,
      projectName: project,
    );

class _Calls {
  final shifts = <int>[];
  int picks = 0;
}

void main() {
  testWidgets('date, search and filter share one row above the list', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(TextField), findsNothing);
    final title = tester.getCenter(find.text('Среда, 28 Февраля')).dy;
    expect(tester.getCenter(find.byTooltip('Поиск по записям')).dy, title);
    expect(tester.getCenter(find.byTooltip('Только billable')).dy, title);
    expect(
      tester.getTopLeft(find.byType(TimesheetEntriesList)).dy,
      lessThan(180),
    );
  });

  testWidgets('arrows shift the date and the title opens the picker', (
    tester,
  ) async {
    final calls = await _pump(tester);
    await tester.tap(find.byTooltip('Назад'));
    await tester.tap(find.byTooltip('Вперёд'));
    await tester.tap(find.text('Среда, 28 Февраля'));
    expect(calls.shifts, [-1, 1]);
    expect(calls.picks, 1);
  });

  testWidgets('search opens in place, filters while typing and resets', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Поиск по записям'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('Среда, 28 Февраля'), findsNothing);

    await tester.enterText(find.byType(TextField), 'альфа');
    await tester.pumpAndSettle();
    expect(find.text('Альфа'), findsOneWidget);
    expect(find.text('Бета'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('По вашему запросу ничего не найдено'), findsOneWidget);

    await tester.tap(find.byTooltip('Закрыть поиск'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Альфа'), findsOneWidget);
    expect(find.text('Бета'), findsOneWidget);
  });

  testWidgets('the billable button toggles the filter', (tester) async {
    await _pump(tester);
    expect(find.byIcon(Icons.paid_outlined), findsOneWidget);
    await tester.tap(find.byTooltip('Только billable'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.paid_rounded), findsOneWidget);
    expect(find.text('Бета'), findsNothing);

    await tester.tap(find.byTooltip('Только billable'));
    await tester.pumpAndSettle();
    expect(find.text('Бета'), findsOneWidget);
  });

  testWidgets('an unfiltered empty day keeps its own message', (tester) async {
    await _pump(tester, entries: const []);
    expect(find.text('Нет записей за этот период'), findsOneWidget);
  });

  testWidgets('fits small screens with large text', (tester) async {
    await _pump(tester, size: const Size(320, 640), textScale: 1.6);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Поиск по записям'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

Future<_Calls> _pump(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
  List<TimeEntry>? entries,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final calls = _Calls();
  final controller = TextEditingController();
  addTearDown(controller.dispose);
  var billableOnly = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => TimesheetContent(
            state: TimesheetReady(
              authUserId: 7,
              anchorDate: DateTime(2024, 2, 28),
              viewMode: TimesheetViewMode.day,
              weekEntries:
                  entries ??
                  [_entry('a', 'Альфа'), _entry('b', 'Бета', billable: false)],
            ),
            embedded: true,
            searchController: controller,
            billableOnly: billableOnly,
            onBillableOnlyChanged: (value) =>
                setState(() => billableOnly = value),
            onSelectDate: (_) {},
            onSelectCalendarDay: (_) {},
            onShift: calls.shifts.add,
            onPickDate: () => calls.picks++,
            onViewChanged: (_) {},
            onRefresh: () async {},
            onAdd: () {},
            onEdit: (_) {},
            onDelete: (_) {},
            onStartTimer: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}
