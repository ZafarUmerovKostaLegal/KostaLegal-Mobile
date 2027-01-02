import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_invoice_logic.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_invoice_create_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_invoice_detail_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_invoice_list_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_invoice_stats_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_registry_edit_cubit.dart';

import '../accounting/accounting_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

const _failure = ServerException('Сервис недоступен');

void main() {
  late FakeInvoices invoices;

  setUp(() => invoices = FakeInvoices());

  group('list', () {
    TtInvoiceListCubit build() {
      final cubit = TtInvoiceListCubit(invoices);
      addTearDown(cubit.close);
      return cubit;
    }

    test('loads drafts page by page without duplicates', () async {
      invoices.invoices = [
        for (var i = 0; i < 60; i++) sampleInvoice(id: 'i$i'),
      ];
      final cubit = build();
      await cubit.start();
      expect(cubit.state.items, hasLength(50));
      expect(cubit.state.hasMore, isTrue);
      await cubit.loadMore();
      expect(cubit.state.items, hasLength(60));
      expect(cubit.state.hasMore, isFalse);
      expect(invoices.listed.last.offset, 50);
    });

    test('filters reload the list once', () async {
      final cubit = build();
      await cubit.start();
      final filters = const TtInvoiceFilters().withClient('k1');
      await cubit.apply(filters);
      await cubit.apply(filters);
      expect(invoices.listed, hasLength(2));
      expect(invoices.listed.last.filters.clientId, 'k1');
    });

    test('error is shown and cleared after a retry', () async {
      invoices.loadError = _failure;
      final cubit = build();
      await cubit.start();
      expect(cubit.state.error, 'Сервис недоступен');
      invoices.loadError = null;
      await cubit.load();
      expect(cubit.state.error, isNull);
      expect(cubit.state.items, hasLength(1));
    });

    test('delete removes the draft or reports the reason', () async {
      final cubit = build();
      await cubit.start();
      invoices.actionError = _failure;
      await cubit.delete(cubit.state.items.single);
      expect(cubit.state.items, hasLength(1));
      expect(cubit.state.message, 'Сервис недоступен');
      expect(cubit.state.busy, isEmpty);
      invoices.actionError = null;
      await cubit.delete(cubit.state.items.single);
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.total, 0);
    });
  });

  group('detail', () {
    Future<TtInvoiceDetailCubit> build() async {
      final cubit = TtInvoiceDetailCubit(id: 'i1', repository: invoices);
      addTearDown(cubit.close);
      await cubit.start();
      return cubit;
    }

    test('loads the card with names', () async {
      final cubit = await build();
      expect(cubit.state.clientName, 'Акме Групп');
      expect(cubit.state.projectName, 'Сделка Альфа');
    });

    test('action refreshes the invoice', () async {
      invoices.onAction = (_, _) => sampleInvoice(status: TtInvoiceStatus.sent);
      final cubit = await build();
      expect(await cubit.markSent(), isTrue);
      expect(cubit.state.invoice?.status, TtInvoiceStatus.sent);
      expect(cubit.state.message, 'Счёт отмечен отправленным');
      expect(cubit.state.busy, isFalse);
    });

    test('failed action keeps the invoice', () async {
      final cubit = await build();
      invoices.actionError = _failure;
      expect(await cubit.markSent(), isFalse);
      expect(cubit.state.invoice?.isDraft, isTrue);
      expect(cubit.state.message, 'Сервис недоступен');
    });

    test('payment warns when the balance is the same', () async {
      invoices.invoices = [sampleInvoice(status: TtInvoiceStatus.sent)];
      final cubit = await build();
      await cubit.pay(const TtPaymentInput(amount: 1));
      expect(cubit.state.message, contains('остаток не изменился'));
      invoices.onAction = (_, _) => sampleInvoice(
        status: TtInvoiceStatus.paid,
        paid: 4850,
        needsDocument: true,
      );
      await cubit.pay(const TtPaymentInput());
      expect(cubit.state.message, contains('Укажите документ'));
    });

    test('large pdf is rejected before the upload', () async {
      final cubit = await build();
      await cubit.replacePdf(
        const TtLocalPdf(
          path: 'a.pdf',
          name: 'a.pdf',
          sizeBytes: ttInvoicePdfMaxBytes + 1,
        ),
      );
      expect(invoices.calls, isEmpty);
      await cubit.replacePdf(
        const TtLocalPdf(path: 'a.pdf', name: 'a.pdf', sizeBytes: 10),
      );
      expect(cubit.state.pdf?.fileName, 'a.pdf');
    });

    test('delete closes the card', () async {
      final cubit = await build();
      await cubit.delete();
      expect(cubit.state.deleted, isTrue);
    });
  });

  group('create', () {
    late FakeReports reports;

    setUp(() {
      reports = FakeReports()
        ..confirmed = [
          confirmation(
            'c1',
            status: 'fully_confirmed',
            from: '2026-11-01',
            to: '2026-11-30',
          ),
        ];
    });

    Future<TtInvoiceCreateCubit> build({TtInvoicePreset? preset}) async {
      final cubit = TtInvoiceCreateCubit(
        invoices: invoices,
        reports: reports,
        today: reportsToday,
        preset: preset,
      );
      addTearDown(cubit.close);
      await cubit.start();
      return cubit;
    }

    test('dates start from today with thirty days to pay', () async {
      final state = (await build()).state;
      expect((state.issueDate, state.dueDate), ('2026-12-18', '2027-01-17'));
      expect((state.periodFrom, state.periodTo), ('2026-12-01', '2026-12-31'));
    });

    test('failed signature check never offers unsigned hours', () async {
      reports.confirmed = [
        confirmation(
          'c1',
          status: 'fully_confirmed',
          from: '2026-11-01',
          to: '2026-11-30',
          snapshotId: 's1',
        ),
      ];
      invoices.signedError = _failure;
      final cubit = await build();
      await cubit.selectProject('p1');
      expect(cubit.state.time, isEmpty);
      expect(cubit.state.pickedTime, isEmpty);
      expect(cubit.state.linesLoaded, isFalse);
      expect(cubit.state.loadingLines, isFalse);
      expect(cubit.state.message, 'Сервис недоступен');

      invoices
        ..signedError = null
        ..signedIds = {'t1'};
      await cubit.loadLines();
      expect(cubit.state.pickedTime, {'t1'});
    });

    test('project takes the signed period and picks everything', () async {
      final cubit = await build();
      await cubit.selectProject('p1');
      final state = cubit.state;
      expect(state.clientId, 'k1');
      expect((state.periodFrom, state.periodTo), ('2026-11-01', '2026-11-30'));
      expect(state.pickedTime, {'t1', 't2'});
      expect(state.timeTotal, 1100);
      expect(state.hoursTotal, 5.5);
      expect(state.expensesTotal, 50);
      await cubit.setPeriod('2026-10-01', '2026-10-31');
      expect(cubit.state.periodFrom, '2026-11-01');
    });

    test('a report preset keeps its own period, not the latest', () async {
      reports.confirmed = [
        ...reports.confirmed,
        confirmation(
          'c0',
          status: 'fully_confirmed',
          from: '2026-10-01',
          to: '2026-10-31',
        ),
      ];
      final state = (await build(
        preset: const TtInvoicePreset(
          projectId: 'p1',
          from: '2026-10-01',
          to: '2026-10-31',
        ),
      )).state;
      expect((state.clientId, state.projectId), ('k1', 'p1'));
      expect((state.periodFrom, state.periodTo), ('2026-10-01', '2026-10-31'));
      expect(state.unsigned, isFalse);
      expect(state.pickedTime, {'t1', 't2'});
    });

    test('a preset for a closed project explains itself', () async {
      final state = (await build(
        preset: const TtInvoicePreset(
          projectId: 'gone',
          from: '2026-10-01',
          to: '2026-10-31',
        ),
      )).state;
      expect(state.projectId, isEmpty);
      expect(state.message, contains('Проект закрыт'));
    });

    test('project without a signed report is blocked until skipped', () async {
      final cubit = await build();
      await cubit.selectProject('p3');
      expect(cubit.state.unsigned, isTrue);
      expect(cubit.state.time, isEmpty);
      await cubit.setSkipOnce(true);
      expect(cubit.state.unsigned, isFalse);
      expect(cubit.state.time, hasLength(2));
      await cubit.setPeriod('2026-10-01', '2026-10-31');
      expect(invoices.calls.last, ('time', 'p3', '2026-10-01', '2026-10-31'));
    });

    test('permanent exception is saved in the project', () async {
      final cubit = await build();
      await cubit.selectProject('p3');
      await cubit.setSkipAlways(true);
      expect(invoices.calls, contains(('skip', 'p3', true)));
      expect(cubit.state.project?.skipsConfirmation, isTrue);
      expect(cubit.state.linesLoaded, isTrue);
    });

    test('unpaid expenses stop the invoice', () async {
      invoices.blocking = const [
        TtBlockingExpense(id: 'E-1', status: 'approved'),
      ];
      final cubit = await build();
      await cubit.selectProject('p1');
      expect(cubit.state.unpaid, hasLength(1));
      expect(cubit.state.linesLoaded, isFalse);
    });

    test('submit sends only the picked rows', () async {
      final cubit = await build();
      await cubit.selectProject('p1');
      cubit
        ..toggleTime('t2')
        ..pickAllExpenses(false);
      await cubit.submit(const TtInvoiceForm(number: ' A-1 '));
      expect(cubit.state.createdId, 'created');
      final draft = invoices.drafts.single;
      expect(draft.timeIds, ['t1']);
      expect(draft.expenseIds, isEmpty);
      expect(draft.number, 'A-1');
      expect(draft.skipConfirmation, isFalse);
      expect(
        invoices.calls,
        contains(('rates', 'USD', '2026-11-01 2026-11-30 2026-12-18')),
      );
    });

    test('nothing picked is a problem', () async {
      final cubit = await build();
      await cubit.submit(const TtInvoiceForm());
      expect(cubit.state.message, 'Выберите клиента');
      await cubit.selectProject('p1');
      cubit
        ..pickAllTime(false)
        ..pickAllExpenses(false);
      await cubit.submit(const TtInvoiceForm());
      expect(cubit.state.message, contains('Отметьте хотя бы одну'));
      expect(invoices.drafts, isEmpty);
    });

    test('project fee is prefilled and can be dropped', () async {
      final cubit = await build();
      await cubit.selectProject('p2');
      expect(cubit.state.withExtraFee, isTrue);
      await cubit.submit(const TtInvoiceForm());
      expect(cubit.state.message, contains('фиксированную сумму'));
      cubit.setExtraFee(false);
      await cubit.submit(const TtInvoiceForm());
      expect(invoices.drafts.single.extraFee, 0);
      expect(invoices.drafts.single.skipConfirmation, isTrue);
    });

    test('own amount needs described services', () async {
      final cubit = await build();
      await cubit.selectProject('p1');
      await cubit.setOwnAmount(true);
      cubit.setOwnCurrency('EUR');
      await cubit.submit(
        const TtInvoiceForm(services: [(description: ' ', amount: '100')]),
      );
      expect(cubit.state.message, contains('описание'));
      await cubit.submit(
        const TtInvoiceForm(
          services: [(description: 'Услуги', amount: '1 000,50')],
        ),
      );
      final draft = invoices.drafts.single;
      expect(draft.currency, 'EUR');
      expect(draft.services.single.amount, 1000.5);
      expect(draft.timeIds, ['t1', 't2']);
    });

    test('taken number gets a clear message', () async {
      final cubit = await build();
      await cubit.selectProject('p1');
      invoices.actionError = const ServerException('Номер уже существует');
      await cubit.submit(const TtInvoiceForm(number: 'A-1'));
      expect(cubit.state.message, contains('таким номером уже есть'));
      expect(cubit.state.submitting, isFalse);
    });
  });

  group('statistics', () {
    test('switches between the registry and the system', () async {
      final cubit = TtInvoiceStatsCubit(
        invoices: invoices,
        registry: FakeAccountingRepository(
          sheets: {registrySystemYear: sampleRows},
        ),
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.selected?.invoiced, 48500);
      cubit.selectCurrency('EUR');
      expect(cubit.state.selected?.currency, 'EUR');
      await cubit.load(source: TtStatsSource.system);
      expect(cubit.state.selected?.invoiced, 8400);
      expect(cubit.state.stats.first.currency, 'USD');
      expect(cubit.state.stats.first.invoiced, 12500);
      invoices.loadError = _failure;
      await cubit.load(source: TtStatsSource.registry);
      expect(cubit.state.error, 'Сервис недоступен');
    });

    test('system stats split partners and skip drafts', () async {
      Map<String, String> row(String partner, String status, [String? parts]) =>
          {
            'currency': 'USD',
            'amount': '100',
            'partner': partner,
            'statusNote': status,
            'partnerShares': ?parts,
          };
      final cubit = TtInvoiceStatsCubit(
        invoices: invoices,
        registry: FakeAccountingRepository(
          sheets: {
            registrySystemYear: [
              row('AAA, NFH', 'Выставлен', 'AAA=0.7;NFH=0.3'),
              row('AAA', 'Черновик'),
              row('AAA', 'Отменён'),
              row('', 'Оплачен'),
            ],
          },
        ),
      );
      addTearDown(cubit.close);
      await cubit.load(source: TtStatsSource.system);
      final stats = cubit.state.stats.single;
      expect(stats.invoiced, 200);
      expect(stats.partners.map((p) => (p.partner, p.amount.round())), [
        ('AAA', 70),
        ('NFH', 30),
      ]);
    });
  });

  group('registry edit', () {
    late FakeAccountingRepository registry;
    late TtRegistryEditCubit cubit;
    const row = {'id': 'sys-i1', 'amount': '100'};

    setUp(() {
      registry = FakeAccountingRepository();
      cubit = TtRegistryEditCubit(invoices: invoices, registry: registry);
      addTearDown(cubit.close);
    });

    test('amount change reminds about the outdated pdf', () async {
      await cubit.saveAmount(row, 150);
      expect(invoices.calls.last, ('amount', 'i1', 150.0));
      expect(cubit.state.message, 'Сумма изменена');
      invoices.stalePdf = 100;
      await cubit.saveAmount(row, 160);
      expect(cubit.state.message, 'Сумма изменена. Не забудьте заменить PDF');
      expect(cubit.state.changes, 2);
    });

    test('system rows change the invoice itself', () async {
      await cubit.setStatus(registrySystemYear, row, 'Оплачен');
      await cubit.saveCommission(row, 5);
      await cubit.saveNote(row, 'Текст', internal: true);
      await cubit.pay(row, 40);
      expect(invoices.calls, [
        ('status', 'i1', 'Оплачен'),
        ('commission', 'i1', 5.0),
        ('internalNote', 'i1', 'Текст'),
        ('pay', 'i1'),
      ]);
      expect(invoices.payments.single.amount, 40);
      expect(cubit.state.changes, 4);
      expect(registry.edits, isEmpty);
    });

    test('manual rows are saved in the registry', () async {
      await cubit.setStatus('2026', const {'id': '7'}, 'Оплачен');
      await cubit.createRow(const {'billedTo': 'Акме'});
      await cubit.patchRow('7', const {'amount': '10'});
      await cubit.saveClientName(const ['i1', 'i2'], 'Новое');
      expect(registry.edits, [
        [
          'patch',
          '7',
          {'statusNote': 'Оплачен'},
        ],
        [
          'create',
          {'billedTo': 'Акме'},
        ],
        [
          'patch',
          '7',
          {'amount': '10'},
        ],
        [
          'name',
          ['i1', 'i2'],
          'Новое',
        ],
      ]);
    });

    test('failure does not count as a change', () async {
      registry.editError = _failure;
      expect(await cubit.patchRow('7', const {'amount': '1'}), isFalse);
      expect(cubit.state.changes, 0);
      expect(cubit.state.message, 'Сервис недоступен');
    });
  });
}
