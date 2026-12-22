import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/time_tracking/domain/timesheet_dates.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_state.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_palette.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/timesheet_content.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/timesheet_view_switcher.dart';

const _entry = TimeEntry(
  id: 'a',
  authUserId: 7,
  workDate: '2024-02-28',
  durationSeconds: 4500,
  isBillable: false,
  description: 'Подготовка договора',
  projectName: 'Проект А',
);

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  testWidgets('palette text stays readable in both themes', (tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final s = theme.colorScheme;
      for (final (name, text, background) in [
        ('strong', s.ttTextStrong, s.surface),
        ('medium', s.ttTextMedium, s.surface),
        ('muted', s.ttTextMuted, s.surface),
        ('strong on subtle', s.ttTextStrong, s.ttSubtle),
        ('accent', s.ttOnAccentSoft, s.ttAccentSoft),
        ('accent strong', s.ttOnAccentStrong, s.ttAccentSoft),
        ('warning', s.ttOnWarningSoft, s.ttWarningSoft),
      ]) {
        expect(
          _contrast(text, background),
          greaterThanOrEqualTo(4.5),
          reason: '$name, ${s.brightness}',
        );
      }
    }
  });

  testWidgets('dark backgrounds and borders are actually dark', (tester) async {
    final s = AppTheme.dark.colorScheme;
    for (final color in [
      s.ttBorder,
      s.ttTrack,
      s.ttSubtle,
      s.ttAccentSoft,
      s.ttWarningSoft,
    ]) {
      expect(color.computeLuminance(), lessThan(0.15));
    }
  });

  testWidgets('entry title and hours are light on the dark theme', (
    tester,
  ) async {
    await _pump(tester, TimesheetViewMode.day);
    final hours = tester.widget<Text>(
      find.descendant(of: find.byType(ListView), matching: find.text('1:15')),
    );
    expect(hours.style!.color!.computeLuminance(), greaterThan(0.5));

    final title = tester.widget<Text>(find.text('Проект А'));
    final span = (title.textSpan! as TextSpan).children!.first as TextSpan;
    expect(span.style!.color!.computeLuminance(), greaterThan(0.5));
  });

  testWidgets('the calendar month title is readable in both themes', (
    tester,
  ) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await _pump(tester, TimesheetViewMode.calendar, theme: theme);
      final title = tester.widget<Text>(find.text('Февраль 2024'));
      expect(
        _contrast(title.style!.color!, theme.colorScheme.surface),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('every view has a dark switcher and no light boxes', (
    tester,
  ) async {
    for (final mode in TimesheetViewMode.values) {
      await _pump(tester, mode);
      expect(find.byType(TimesheetViewSwitcher), findsOneWidget);
      final boxes = tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(TimesheetContent),
              matching: find.byType(DecoratedBox),
            ),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((decoration) => decoration.color)
          .nonNulls
          .where((color) => color.a == 1);
      for (final color in boxes) {
        expect(color.computeLuminance(), lessThan(0.5), reason: mode.name);
      }
      expect(tester.takeException(), isNull);
    }
  });
}

Future<void> _pump(
  WidgetTester tester,
  TimesheetViewMode mode, {
  ThemeData? theme,
}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = TextEditingController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.dark,
      home: Scaffold(
        body: TimesheetContent(
          state: TimesheetReady(
            authUserId: 7,
            anchorDate: DateTime(2024, 2, 28),
            viewMode: mode,
            weekEntries: const [_entry],
          ),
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
          onAdd: () {},
          onEdit: (_) {},
          onDelete: (_) {},
          onStartTimer: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
