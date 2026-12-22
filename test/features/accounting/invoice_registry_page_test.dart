import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';
import 'package:kosta_legal/features/accounting/presentation/bloc/invoice_registry_cubit.dart';
import 'package:kosta_legal/features/accounting/presentation/pages/invoice_registry_page.dart';
import 'package:kosta_legal/features/accounting/presentation/widgets/registry_row_card.dart';

import 'accounting_test_support.dart';

late InvoiceRegistryCubit _cubit;

Future<void> _pump(WidgetTester t, FakeAccountingRepository repo) async {
  usePhoneView(t);
  _cubit = InvoiceRegistryCubit(repository: repo);
  addTearDown(_cubit.close);
  await t.pumpWidget(
    accountingFrame(
      BlocProvider.value(value: _cubit, child: const InvoiceRegistryPage()),
    ),
  );
  await t.pumpAndSettle();
}

Finder _strip(String key) => find
    .descendant(of: find.byKey(Key(key)), matching: find.byType(Scrollable))
    .first;

Future<void> _tapChip(
  WidgetTester t,
  String label, {
  double delta = 80,
  Type type = FilterChip,
}) async {
  final chip = find.widgetWithText(type, label);
  await t.scrollUntilVisible(
    chip,
    delta,
    scrollable: _strip('registry-filters'),
  );
  await t.pumpAndSettle();
  await t.tap(chip);
  await t.pumpAndSettle();
}

void main() {
  setUp(InvoiceRegistryCubit.resetMemory);

  testWidgets('lists rows with totals and a summary line', (t) async {
    await _pump(t, FakeAccountingRepository());

    expect(find.byType(RegistryRowCard), findsNWidgets(3));
    expect(find.text('Masdar Clean Energy'), findsOneWidget);
    expect(find.text('Инвойс 2026 · показано 3 из 3'), findsOneWidget);
    expect(find.text('Выставлено по валютам'), findsOneWidget);
    expect(find.textContaining('15,700.00'), findsOneWidget);
    expect(find.text('Остаток 12,500.00'), findsOneWidget);
  });

  testWidgets('shows a skeleton while the sheet loads', (t) async {
    final repo = FakeAccountingRepository();
    final gate = Completer<void>();
    repo.gates['2026'] = gate;
    usePhoneView(t);
    _cubit = InvoiceRegistryCubit(repository: repo);
    addTearDown(_cubit.close);
    await t.pumpWidget(
      accountingFrame(
        BlocProvider.value(value: _cubit, child: const InvoiceRegistryPage()),
      ),
    );
    await t.pump();

    expect(find.byType(RegistryRowCard), findsNothing);
    expect(find.textContaining('показано'), findsNothing);

    gate.complete();
    await t.pumpAndSettle();
    expect(find.byType(RegistryRowCard), findsNWidgets(3));
  });

  testWidgets('search narrows the list and can be cleared', (t) async {
    await _pump(t, FakeAccountingRepository());

    await t.enterText(find.byType(TextField).first, 'acwa');
    await t.pumpAndSettle();
    expect(find.byType(RegistryRowCard), findsOneWidget);
    expect(find.text('Инвойс 2026 · показано 1 из 3'), findsOneWidget);

    await t.enterText(find.byType(TextField).first, 'нет такого');
    await t.pumpAndSettle();
    expect(find.text('Ничего не найдено'), findsOneWidget);

    await t.tap(find.text('Сбросить всё'));
    await t.pumpAndSettle();
    expect(find.byType(RegistryRowCard), findsNWidgets(3));
    expect(_cubit.state.filter.search, '');
  });

  testWidgets('status sheet applies the chosen statuses', (t) async {
    await _pump(t, FakeAccountingRepository());

    await _tapChip(t, 'Статус');
    expect(find.text('Показать все'), findsOneWidget);
    await t.tap(find.widgetWithText(CheckboxListTile, 'Оплачен'));
    await t.pump();
    await t.tap(find.widgetWithText(CheckboxListTile, 'Черновик'));
    await t.pump();
    expect(find.text('Применить (2)'), findsOneWidget);
    await t.tap(find.text('Применить (2)'));
    await t.pumpAndSettle();

    expect(_cubit.state.filter.statuses, {'Оплачен', 'Черновик'});
    expect(find.byType(RegistryRowCard), findsNWidgets(2));
    expect(find.text('Masdar Clean Energy'), findsNothing);
    expect(find.widgetWithText(FilterChip, 'Статус · 2'), findsOneWidget);

    await _tapChip(t, 'Сбросить', delta: -80, type: ActionChip);
    expect(_cubit.state.filter.activeCount, 0);
    expect(find.byType(RegistryRowCard), findsNWidgets(3));
  });

  testWidgets('a single choice becomes the chip label', (t) async {
    await _pump(t, FakeAccountingRepository());

    await _tapChip(t, 'Валюта');
    await t.tap(find.widgetWithText(CheckboxListTile, 'EUR'));
    await t.pump();
    await t.tap(find.text('Применить (1)'));
    await t.pumpAndSettle();

    expect(find.widgetWithText(FilterChip, 'EUR'), findsOneWidget);
    expect(find.text('ACWA Power'), findsOneWidget);
    expect(find.byType(RegistryRowCard), findsOneWidget);
  });

  testWidgets('dismissing a filter sheet keeps the filter', (t) async {
    await _pump(t, FakeAccountingRepository());

    await _tapChip(t, 'Партнёр');
    await t.tap(find.widgetWithText(CheckboxListTile, 'AAA'));
    await t.pump();
    await t.tapAt(const Offset(195, 40));
    await t.pumpAndSettle();

    expect(_cubit.state.filter.partners, isEmpty);
    expect(find.byType(RegistryRowCard), findsNWidgets(3));
  });

  testWidgets('period sheet filters by number', (t) async {
    await _pump(t, FakeAccountingRepository());

    await _tapChip(t, 'Период и номер');
    expect(find.text('МЕСЯЦ ВЫСТАВЛЕНИЯ'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TextField, 'Номер инвойса или №'),
      '039',
    );
    await t.tap(find.text('Применить'));
    await t.pumpAndSettle();

    expect(_cubit.state.filter.numberQuery, '039');
    expect(find.byType(RegistryRowCard), findsOneWidget);
    expect(find.text('Nur Kashkadarya'), findsOneWidget);
  });

  testWidgets('period sheet filters by month', (t) async {
    await _pump(t, FakeAccountingRepository());

    await _tapChip(t, 'Период и номер');
    final october = find.text('Октябрь');
    await t.ensureVisible(october);
    await t.tap(october);
    await t.pump();
    await t.tap(find.text('Применить'));
    await t.pumpAndSettle();

    expect(_cubit.state.filter.months, {10});
    expect(find.byType(RegistryRowCard), findsOneWidget);
  });

  testWidgets('switching the year loads the other sheet', (t) async {
    final repo = FakeAccountingRepository(
      sheets: {
        '2026': sampleRows,
        registrySystemYear: [sampleRows.last],
      },
    );
    await _pump(t, repo);

    await t.tap(find.widgetWithText(ChoiceChip, '2026 (система)'));
    await t.pumpAndSettle();

    expect(_cubit.state.year, registrySystemYear);
    expect(find.byType(RegistryRowCard), findsOneWidget);
    expect(
      find.text('2026 (система) · показано 1 из 1 · инвойсы из системы'),
      findsOneWidget,
    );
  });

  testWidgets('an empty sheet says so without a reset button', (t) async {
    await _pump(t, FakeAccountingRepository(sheets: {'2026': const []}));

    expect(find.text('На этом листе пока нет строк'), findsOneWidget);
    expect(find.text('Сбросить всё'), findsNothing);
    expect(find.text('Выставлено по валютам'), findsNothing);
  });

  testWidgets('the checklist sheet has no currency totals', (t) async {
    InvoiceRegistryCubit.resetMemory();
    final repo = FakeAccountingRepository(
      sheets: {
        '2026': sampleRows,
        registryChecklistYear: [
          {'id': 'c1', 'seqNo': '1', 'billedTo': 'Client', 'amount': '10'},
        ],
      },
    );
    await _pump(t, repo);

    final chip = find.widgetWithText(ChoiceChip, 'Check list');
    await t.scrollUntilVisible(chip, 80, scrollable: _strip('registry-years'));
    await t.pumpAndSettle();
    await t.tap(chip);
    await t.pumpAndSettle();

    expect(find.byType(RegistryRowCard), findsOneWidget);
    expect(find.text('Выставлено по валютам'), findsNothing);
  });

  testWidgets('errors offer a retry that reloads the sheet', (t) async {
    final repo = FakeAccountingRepository()
      ..sheetErrors['2026'] = const NetworkException('Нет сети');
    await _pump(t, repo);

    expect(find.text('Реестр не загрузился'), findsOneWidget);
    expect(find.text('Нет сети'), findsOneWidget);

    repo.sheetErrors.clear();
    await t.tap(find.text('Повторить'));
    await t.pumpAndSettle();
    expect(find.byType(RegistryRowCard), findsNWidgets(3));
  });

  testWidgets('pull to refresh reloads the sheet', (t) async {
    final repo = FakeAccountingRepository();
    await _pump(t, repo);
    repo.sheets['2026'] = [sampleRows.first];

    await t.fling(find.byType(CustomScrollView), const Offset(0, 400), 1000);
    await t.pumpAndSettle();

    expect(repo.requested, ['2026', '2026']);
    expect(find.byType(RegistryRowCard), findsOneWidget);
  });

  testWidgets('tapping a row opens its details', (t) async {
    await _pump(t, FakeAccountingRepository());

    await t.tap(find.text('ACWA Power'));
    await t.pumpAndSettle();

    expect(find.text('ИНВОЙС 2026 · № 40'), findsOneWidget);
    expect(find.text('СУММА'), findsOneWidget);
    expect(find.text('8,400.00'), findsWidgets);
    expect(find.text('Партнёр'), findsWidgets);
    expect(find.text('VGB'), findsWidgets);
    expect(find.text('Due diligence'), findsWidgets);
  });

  testWidgets('long press on a detail copies its value', (t) async {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await _pump(t, FakeAccountingRepository());

    await t.tap(find.text('ACWA Power'));
    await t.pumpAndSettle();
    await t.longPress(find.text('KL-2026-040').last);
    await t.pumpAndSettle();

    expect(copied, ['KL-2026-040']);
    expect(find.textContaining('скопировано'), findsOneWidget);
  });
}
