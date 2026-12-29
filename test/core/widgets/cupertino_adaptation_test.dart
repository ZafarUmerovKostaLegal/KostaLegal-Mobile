import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/platform/app_platform.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/adaptive_controls.dart';
import 'package:kosta_legal/core/widgets/adaptive_pickers.dart';
import 'package:kosta_legal/core/widgets/app_chip_strip.dart';
import 'package:kosta_legal/core/widgets/app_controls.dart';
import 'package:kosta_legal/core/widgets/app_icon.dart';
import 'package:kosta_legal/core/widgets/app_scroll_behavior.dart';
import 'package:kosta_legal/core/widgets/app_sheet.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';
import 'package:kosta_legal/core/widgets/glass_surface.dart';
import 'package:kosta_legal/core/widgets/liquid_glass.dart';
import 'package:kosta_legal/features/tickets/presentation/widgets/ticket_filter_dropdown.dart';

const _ios = TargetPlatformVariant({TargetPlatform.iOS});
const _both = TargetPlatformVariant({
  TargetPlatform.iOS,
  TargetPlatform.android,
});

Future<BuildContext> _pump(WidgetTester tester, [Widget? child]) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      scrollBehavior: const AppScrollBehavior(),
      home: Scaffold(
        body: Builder(
          builder: (inner) {
            context = inner;
            return Center(child: child);
          },
        ),
      ),
    ),
  );
  return context;
}

void main() {
  testWidgets('ticket choices open a sheet instead of a menu', (tester) async {
    String? picked;
    await _pump(
      tester,
      TicketFilterDropdown(
        placeholder: 'Приоритет',
        selectedValue: 'low',
        options: const [
          TicketFilterOption(value: 'low', label: 'Низкий'),
          TicketFilterOption(value: 'high', label: 'Высокий'),
        ],
        onChanged: (value) => picked = value,
      ),
    );
    await tester.tap(find.text('Низкий'));
    await tester.pumpAndSettle();
    expect(find.byType(AppSheetLayout), findsOneWidget);
    await tester.tap(find.text('Высокий'));
    await tester.pumpAndSettle();
    expect(picked, 'high');
    expect(find.byType(AppSheetLayout), findsNothing);
  }, variant: _both);

  testWidgets('the theme follows the platform', (tester) async {
    final context = await _pump(tester);
    final theme = Theme.of(context);
    final ios = AppPlatform.isCupertino;
    expect(
      theme.scaffoldBackgroundColor,
      ios ? const Color(0xFFF2F2F7) : const Color(0xFFF5F6F8),
    );
    expect(theme.textTheme.bodyMedium?.fontFamily == 'Montserrat', !ios);
    expect(theme.splashFactory == NoSplash.splashFactory, ios);
  }, variant: _both);

  testWidgets('controls use the native look', (tester) async {
    var tapped = 0;
    await _pump(
      tester,
      Column(
        children: [
          const AppIcon(Icons.search_rounded),
          const AppSpinner(),
          AppFab(
            onPressed: () => tapped++,
            tooltip: 'Создать',
            child: const AppIcon(Icons.add_rounded),
          ),
        ],
      ),
    );
    final ios = AppPlatform.isCupertino;
    final native = ios ? findsOneWidget : findsNothing;
    final material = ios ? findsNothing : findsOneWidget;
    expect(find.byIcon(CupertinoIcons.search), native);
    expect(find.byIcon(Icons.search_rounded), material);
    expect(find.byType(CupertinoActivityIndicator), native);
    expect(find.byType(CircularProgressIndicator), material);
    expect(find.byType(LiquidGlass), native);
    expect(find.byType(FloatingActionButton), material);
    expect(tester.getSize(find.byType(AppFab)), const Size.square(48));
    await tester.tap(find.byTooltip('Создать'));
    expect(tapped, 1);
  }, variant: _both);

  testWidgets('a disabled button does not react', (tester) async {
    await _pump(
      tester,
      const AppFab(onPressed: null, child: AppIcon(Icons.add_rounded)),
    );
    await tester.tap(find.byType(AppFab));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }, variant: _both);

  testWidgets('segments share the width and skip disabled ones', (
    tester,
  ) async {
    final picked = <int>[];
    await _pump(
      tester,
      SizedBox(
        width: 240,
        child: AppSegmentedControl<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('Проекты')),
            ButtonSegment(value: 2, label: Text('Очень длинное название')),
            ButtonSegment(value: 3, label: Text('Люди'), enabled: false),
          ],
          selected: const {1},
          onSelectionChanged: (next) => picked.add(next.single),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Проекты'), warnIfMissed: false);
    await tester.tap(find.text('Люди'), warnIfMissed: false);
    expect(picked, isEmpty);
    await tester.tap(find.text('Очень длинное название'));
    expect(picked, [2]);
    expect(
      tester.getSize(find.byType(AppSegmentedControl<int>)),
      const Size(240, 44),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('search clears itself or closes', (tester) async {
    final queries = <String>[];
    var closed = 0;
    await _pump(
      tester,
      Column(
        children: [
          AppSearchField(hint: 'Поиск', onChanged: queries.add),
          AppSearchField(
            hint: 'Второй',
            onChanged: (_) {},
            onClose: () => closed++,
          ),
        ],
      ),
    );
    expect(find.byTooltip('Очистить'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'акт');
    await tester.pump();
    await tester.tap(find.byTooltip('Очистить'));
    await tester.pump();
    expect(queries, ['акт', '']);
    expect(find.text('акт'), findsNothing);
    await tester.tap(find.byTooltip('Закрыть поиск'));
    expect(closed, 1);
  }, variant: _both);

  testWidgets('filter strip scrolls and reports a choice', (tester) async {
    int? picked;
    await _pump(
      tester,
      AppChipStrip(
        children: [
          for (var i = 0; i < 12; i++)
            ChoiceChip(
              label: Text('Фильтр $i'),
              selected: i == 0,
              onSelected: (_) => picked = i,
            ),
        ],
      ),
    );
    expect(tester.getSize(find.byType(AppChipStrip)).height, 40);
    await tester.ensureVisible(find.text('Фильтр 11'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Фильтр 11'));
    expect(picked, 11);
    expect(tester.takeException(), isNull);
  }, variant: _both);

  testWidgets('a section button stays compact beside the search', (
    tester,
  ) async {
    var taps = 0;
    final search = TextEditingController();
    addTearDown(search.dispose);
    await _pump(
      tester,
      SizedBox(
        width: 296,
        child: Row(
          children: [
            Expanded(
              child: AppSearchField(
                controller: search,
                hint: 'Поиск',
                onChanged: (_) {},
              ),
            ),
            const SizedBox(width: 8),
            AppDropButton(
              label: 'Подтверждённые партнёрами',
              tooltip: 'Раздел',
              badge: 120,
              onTap: () => taps++,
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('99+'), findsOneWidget);
    expect(tester.getSize(find.byType(AppSearchField)).width, 140);
    await tester.tap(find.byTooltip('Раздел'));
    expect(taps, 1);
  }, variant: _both);

  testWidgets('segments report the chosen value', (tester) async {
    var value = 1;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => AppSegmentedControl<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('Один')),
            ButtonSegment(value: 2, label: Text('Два')),
          ],
          selected: {value},
          onSelectionChanged: (next) => setState(() => value = next.single),
        ),
      ),
    );
    await tester.tap(find.text('Два'));
    await tester.pumpAndSettle();
    expect(value, 2);
  }, variant: _both);

  testWidgets('the date wheel returns the picked day', (tester) async {
    final context = await _pump(tester);
    final result = showAppDatePicker(
      context: context,
      initialDate: DateTime(2026, 5, 10),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: 'Дата копии',
    );
    await tester.pumpAndSettle();
    expect(find.text('Дата копии'), findsOneWidget);
    tester
        .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
        .onDateTimeChanged(DateTime(2026, 5, 12));
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(await result, DateTime(2026, 5, 12));
  }, variant: _ios);

  testWidgets('a start date outside the bounds is clamped', (tester) async {
    final context = await _pump(tester);
    final result = showAppDatePicker(
      context: context,
      initialDate: DateTime(2035),
      firstDate: DateTime(2020),
      lastDate: DateTime(2026, 6, 1, 15, 30),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(await result, DateTime(2026, 6, 1));
  }, variant: _ios);

  testWidgets('the range never ends before it starts', (tester) async {
    final context = await _pump(tester);
    final result = showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(
        start: DateTime(2026, 5, 10),
        end: DateTime(2026, 5, 20),
      ),
      saveText: 'Показать',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('По '));
    await tester.pumpAndSettle();
    tester
        .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
        .onDateTimeChanged(DateTime(2026, 5, 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Показать'));
    await tester.pumpAndSettle();
    expect(
      await result,
      DateTimeRange(start: DateTime(2026, 5, 3), end: DateTime(2026, 5, 3)),
    );
  }, variant: _ios);

  testWidgets('dismissing the time wheel returns nothing', (tester) async {
    final context = await _pump(tester);
    final result = showAppTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 5),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(await result, isNull);
  }, variant: _ios);

  testWidgets('confirmation is a native alert', (tester) async {
    final context = await _pump(tester);
    for (final (button, expected) in [('Удалить', true), ('Отмена', false)]) {
      final result = showAppConfirmSheet(
        context: context,
        title: 'Удалить запись?',
        confirmLabel: 'Удалить',
        danger: true,
      );
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(await result, expected);
    }
  }, variant: _ios);

  testWidgets('an action sheet is glass and returns the choice', (
    tester,
  ) async {
    final context = await _pump(tester);
    final result = showAppActionSheet<int>(
      context: context,
      title: 'Карточка',
      actions: const [
        AppSheetActionItem(
          value: 7,
          icon: Icons.edit_outlined,
          label: 'Правка',
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AppSheetFrame),
        matching: find.byType(LiquidGlass),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Правка'));
    await tester.pumpAndSettle();
    expect(await result, 7);
  }, variant: _ios);

  testWidgets('tabs can be dragged on iOS only', (tester) async {
    final picked = <int>[];
    await _pump(
      tester,
      FloatingNavBar(
        selectedIndex: 0,
        onSelected: picked.add,
        items: [
          for (final label in ['А', 'Б', 'В'])
            FloatingNavItem(
              label: label,
              icon: Icons.folder_outlined,
              selectedIcon: Icons.folder_rounded,
            ),
        ],
      ),
    );
    final gesture = await tester.startGesture(tester.getCenter(find.text('А')));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveTo(tester.getCenter(find.text('В')));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(picked, AppPlatform.isCupertino ? [2] : isEmpty);
  }, variant: _both);

  testWidgets('lists get a native scrollbar', (tester) async {
    await _pump(
      tester,
      ListView(children: [for (var i = 0; i < 40; i++) Text('$i')]),
    );
    expect(
      find.byType(CupertinoScrollbar),
      AppPlatform.isCupertino ? findsOneWidget : findsNothing,
    );
  }, variant: _both);

  testWidgets('glass falls back to blur without the shader', (tester) async {
    await _pump(
      tester,
      const GlassSurface(width: 80, height: 40, child: Text('стекло')),
    );
    expect(LiquidGlassShader.program.value, isNull);
    expect(find.byType(LiquidGlass), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.getSize(find.byType(GlassSurface)), const Size(80, 40));
  }, variant: _ios);
}
