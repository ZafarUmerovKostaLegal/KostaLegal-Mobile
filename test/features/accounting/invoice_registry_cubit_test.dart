import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';
import 'package:kosta_legal/features/accounting/presentation/bloc/invoice_registry_cubit.dart';

import 'accounting_test_support.dart';

const _years = [
  RegistryYear(
    id: '2026',
    sheetName: 'Инвойс 2026',
    mode: RegistrySheetMode.active,
    rowCount: 3,
  ),
  RegistryYear(
    id: registrySystemYear,
    sheetName: '2026 (система)',
    mode: RegistrySheetMode.system,
    rowCount: 1,
  ),
];

void main() {
  setUp(InvoiceRegistryCubit.resetMemory);

  test('starts on 2026 with the default year list while loading', () {
    final cubit = InvoiceRegistryCubit(repository: FakeAccountingRepository());
    expect(cubit.state.year, '2026');
    expect(cubit.state.load, RegistryLoad.loading);
    expect(cubit.state.yearIds, registryYearIds);
    expect(cubit.state.columns.first.key, 'seqNo');
    cubit.close();
  });

  test('start loads the sheet and the server year list', () async {
    final repo = FakeAccountingRepository(years: _years);
    final cubit = InvoiceRegistryCubit(repository: repo);
    await cubit.start();
    await pumpEventQueue();

    expect(cubit.state.load, RegistryLoad.ready);
    expect(cubit.state.rows, sampleRows);
    expect(cubit.state.visible, sampleRows);
    expect(cubit.state.mode, RegistrySheetMode.active);
    expect(cubit.state.yearIds, ['2026', registrySystemYear]);
    expect(repo.requested, ['2026']);
    await cubit.close();
  });

  test('a failing year list keeps the defaults', () async {
    final repo = FakeAccountingRepository(yearsError: Exception('offline'));
    final cubit = InvoiceRegistryCubit(repository: repo);
    await cubit.start();
    await pumpEventQueue();

    expect(cubit.state.load, RegistryLoad.ready);
    expect(cubit.state.yearIds, registryYearIds);
    await cubit.close();
  });

  test('known exceptions show their message, others a generic one', () async {
    final repo = FakeAccountingRepository()
      ..sheetErrors['2026'] = const ServerException('Нет доступа');
    final cubit = InvoiceRegistryCubit(repository: repo);
    await cubit.start();
    expect(cubit.state.load, RegistryLoad.failure);
    expect(cubit.state.error, 'Нет доступа');

    repo.sheetErrors['2026'] = StateError('boom');
    await cubit.refresh();
    expect(cubit.state.load, RegistryLoad.failure);
    expect(cubit.state.error, contains('Не удалось загрузить реестр'));

    repo.sheetErrors.remove('2026');
    await cubit.refresh();
    expect(cubit.state.load, RegistryLoad.ready);
    expect(cubit.state.error, isNull);
    await cubit.close();
  });

  test('refresh reloads silently without a loading state', () async {
    final repo = FakeAccountingRepository();
    final cubit = InvoiceRegistryCubit(repository: repo);
    await cubit.start();

    final loads = <RegistryLoad>[];
    final sub = cubit.stream.listen((s) => loads.add(s.load));
    repo.sheets['2026'] = [sampleRows.first];
    await cubit.refresh();
    await pumpEventQueue();
    await sub.cancel();

    expect(loads, [RegistryLoad.ready]);
    expect(cubit.state.rows, [sampleRows.first]);
    await cubit.close();
  });

  test('selecting a year clears rows and loads that sheet', () async {
    final repo = FakeAccountingRepository(
      sheets: {
        '2026': sampleRows,
        registrySystemYear: [sampleRows.last],
      },
    );
    final cubit = InvoiceRegistryCubit(repository: repo);
    await cubit.start();

    final future = cubit.selectYear(registrySystemYear);
    expect(cubit.state.year, registrySystemYear);
    expect(cubit.state.rows, isEmpty);
    expect(cubit.state.load, RegistryLoad.loading);
    await future;

    expect(cubit.state.rows, [sampleRows.last]);
    expect(cubit.state.mode, RegistrySheetMode.system);
    expect(cubit.state.columns.last.label, 'Внутреннее примечание');
    expect(repo.requested, ['2026', registrySystemYear]);

    await cubit.selectYear(registrySystemYear);
    expect(repo.requested, hasLength(2));
    await cubit.close();
  });

  test('a stale response from a previous year is ignored', () async {
    final repo = FakeAccountingRepository(
      sheets: {
        '2026': sampleRows,
        '2025': [sampleRows.first],
      },
    );
    final gate = Completer<void>();
    repo.gates['2026'] = gate;
    final cubit = InvoiceRegistryCubit(repository: repo);

    final first = cubit.start();
    await cubit.selectYear('2025');
    gate.complete();
    await first;

    expect(cubit.state.year, '2025');
    expect(cubit.state.rows, [sampleRows.first]);
    await cubit.close();
  });

  test('filters narrow visible rows and are remembered per year', () async {
    final repo = FakeAccountingRepository(
      sheets: {'2026': sampleRows, '2025': sampleRows},
    );
    final cubit = InvoiceRegistryCubit(repository: repo);
    await cubit.start();

    cubit.setFilter(const RegistryFilter(currencies: {'USD'}));
    expect(cubit.state.visible.map((r) => r['id']), ['1', '3']);
    cubit.search('устав');
    expect(cubit.state.visible.map((r) => r['id']), ['3']);
    expect(cubit.state.filter.currencies, {'USD'});

    await cubit.selectYear('2025');
    expect(cubit.state.filter.activeCount, 0);
    expect(cubit.state.filter.search, '');
    expect(cubit.state.visible, sampleRows);

    await cubit.selectYear('2026');
    expect(cubit.state.filter.currencies, {'USD'});
    expect(cubit.state.filter.search, 'устав');

    cubit.clearFilters();
    expect(cubit.state.filter.activeCount, 0);
    expect(cubit.state.filter.search, 'устав');
    await cubit.close();
  });

  test('visible rows are not searched by the computed usd column', () async {
    final repo = FakeAccountingRepository();
    final cubit = InvoiceRegistryCubit(repository: repo);
    await cubit.start();
    cubit.search('12,500.00');
    expect(cubit.state.visible, isEmpty);
    cubit.search('12500');
    expect(cubit.state.visible.map((r) => r['id']), ['1']);
    await cubit.close();
  });

  test('the last year and filters survive a new cubit', () async {
    final repo = FakeAccountingRepository(
      sheets: {'2026': sampleRows, '2024': sampleRows},
    );
    final first = InvoiceRegistryCubit(repository: repo);
    await first.start();
    await first.selectYear('2024');
    first.setFilter(const RegistryFilter(partners: {'AAA'}));
    await first.close();

    final second = InvoiceRegistryCubit(repository: repo);
    expect(second.state.year, '2024');
    await second.start();
    await second.selectYear('2026');
    await second.selectYear('2024');
    expect(second.state.filter.partners, {'AAA'});
    await second.close();
  });

  test('closing during a load does not emit', () async {
    final repo = FakeAccountingRepository();
    final gate = Completer<void>();
    repo.gates['2026'] = gate;
    final cubit = InvoiceRegistryCubit(repository: repo);
    final load = cubit.start();
    await cubit.close();
    gate.complete();
    await expectLater(load, completes);
  });
}
