import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/time_tracking/domain/timesheet_dates.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_state.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_palette.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/timesheet_closed_days.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/timesheet_content.dart';

TimesheetReady _state(
  DateTime anchor, {
  TimesheetViewMode mode = TimesheetViewMode.day,
  bool submitted = false,
  bool canOverride = false,
  bool locked = true,
}) => TimesheetReady(
  authUserId: 7,
  anchorDate: anchor,
  viewMode: mode,
  weekEntries: const [],
  weekSubmitted: submitted,
  periodLocked: locked,
  canOverrideLock: canOverride,
);

void main() {
  group('isDayClosed', () {
    final tuesday = DateTime.utc(2026, 12, 15, 9);

    test('splits a calendar week between two reporting weeks', () {
      final state = _state(DateTime(2026, 12, 9));
      expect(state.isDayClosed('2026-12-11', tuesday), isTrue);
      expect(state.isDayClosed('2026-12-12', tuesday), isFalse);
    });

    test('opens until Monday noon in Tashkent', () {
      final state = _state(DateTime(2026, 12, 9));
      expect(
        state.isDayClosed('2026-12-11', DateTime.utc(2026, 12, 14, 6, 59)),
        isFalse,
      );
      expect(
        state.isDayClosed('2026-12-11', DateTime.utc(2026, 12, 14, 7)),
        isTrue,
      );
    });

    test('a submitted week closes only its own days', () {
      final monday = DateTime.utc(2026, 12, 14, 5);
      final state = _state(DateTime(2026, 12, 9), submitted: true);
      expect(state.isDayClosed('2026-12-10', monday), isTrue);
      expect(state.isDayClosed('2026-12-12', monday), isFalse);
    });
  });

  testWidgets('closed days are yellow with a one-line legend', (t) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await _pump(t, _state(DateTime(2024, 2, 28)), theme: theme);
      expect(
        t
            .widget<Material>(find.byKey(const ValueKey('week-day-2024-02-28')))
            .color,
        theme.colorScheme.ttClosedSoft,
      );
      expect(find.byType(ClosedDaysLegend), findsOneWidget);
      expect(t.getSize(find.byType(ClosedDaysLegend)).height, lessThan(26));
      expect(find.textContaining('Отчётный период закрыт'), findsNothing);
    }
  });

  testWidgets('the calendar marks closed days too', (t) async {
    await _pump(
      t,
      _state(DateTime(2024, 2, 28), mode: TimesheetViewMode.calendar),
    );
    expect(
      t
          .widget<Material>(find.byKey(const ValueKey('month-day-2024-02-14')))
          .color,
      AppTheme.light.colorScheme.ttClosedSoft,
    );
    expect(find.byType(ClosedDaysLegend), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('open weeks have no legend and keep the add button', (t) async {
    final future = DateTime.now().add(const Duration(days: 21));
    var added = 0;
    await _pump(t, _state(future, locked: false), onAdd: () => added++);
    expect(find.byType(ClosedDaysLegend), findsNothing);
    await t.tap(find.byIcon(Icons.add_rounded));
    expect(added, 1);
  });

  testWidgets('legend and the lock button both explain the closure', (t) async {
    var added = 0;
    await _pump(t, _state(DateTime(2024, 2, 28)), onAdd: () => added++);
    for (final target in [
      find.byType(ClosedDaysLegend),
      find.byTooltip('День закрыт'),
    ]) {
      await t.tap(target);
      await t.pumpAndSettle();
      expect(find.text('Почему дни жёлтые'), findsOneWidget);
      expect(find.textContaining('понедельник в 12:00'), findsOneWidget);
      await t.tap(find.text('Понятно'));
      await t.pumpAndSettle();
    }
    expect(added, 0);
  });

  test('an unlocked day is open while its neighbours stay closed', () {
    final state = _state(
      DateTime(2026, 12, 9),
    ).copyWith(unlockedDays: {'2026-12-09'});
    final now = DateTime.utc(2026, 12, 15, 9);
    expect(state.isDayClosed('2026-12-09', now), isFalse);
    expect(state.isDayClosed('2026-12-10', now), isTrue);
    expect(state.editsBlocked, isFalse);
    expect(
      state.copyWith(anchorDate: DateTime(2026, 12, 10)).editsBlocked,
      isTrue,
    );
  });

  testWidgets('an employee can say the day was opened', (t) async {
    var unlocked = 0;
    await _pump(t, _state(DateTime(2024, 2, 28)), onUnlocked: () => unlocked++);
    await t.tap(find.byTooltip('День закрыт'));
    await t.pumpAndSettle();
    await t.tap(find.text('Мне открыли день'));
    await t.pumpAndSettle();
    expect(unlocked, 1);
    expect(find.text('Почему дни жёлтые'), findsNothing);
  });

  testWidgets('people who may override see that and can still add', (t) async {
    var added = 0;
    await _pump(
      t,
      _state(DateTime(2024, 2, 28), canOverride: true),
      onAdd: () => added++,
    );
    expect(find.text('Закрытые дни, вам правки доступны'), findsOneWidget);
    await t.tap(find.byIcon(Icons.add_rounded));
    expect(added, 1);
  });
}

Future<void> _pump(
  WidgetTester t,
  TimesheetReady state, {
  ThemeData? theme,
  VoidCallback? onAdd,
  VoidCallback? onUnlocked,
}) async {
  t.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final controller = TextEditingController();
  addTearDown(controller.dispose);
  await t.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: TimesheetContent(
          state: state,
          embedded: true,
          searchController: controller,
          billableOnly: false,
          onBillableOnlyChanged: (_) {},
          onSelectDate: (_) {},
          onSelectCalendarDay: (_) {},
          onShift: (_) {},
          onPickDate: () {},
          onViewChanged: (_) {},
          onRefresh: () async {},
          onAdd: onAdd ?? () {},
          onUnlocked: onUnlocked,
          onEdit: (_) {},
          onDelete: (_) {},
          onStartTimer: (_) {},
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}
