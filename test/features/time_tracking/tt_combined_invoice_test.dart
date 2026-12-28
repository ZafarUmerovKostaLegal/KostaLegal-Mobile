import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_combined_templates_store.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_invoice_document_codec.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_invoices_gateway.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_combined_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice_document.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_combined_logic.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_combined_invoice_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tt_combined_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

const _template = CombinedTemplate(
  id: 'x',
  name: 'Холдинг',
  payerId: 'k1',
  projectIds: ['p1', 'gone', 'p2'],
  allocation: CombinedAllocation.equal,
  layout: CombinedLayout.perProject,
  feeTitle: 'Fees',
  split: [
    CombinedPayer(clientId: 'k1', percent: 70),
    CombinedPayer(clientId: 'k2', percent: 30),
  ],
);

void main() {
  group('split', () {
    test('equal shares give exactly 100%', () {
      expect(equalPercents(1), [100]);
      expect(equalPercents(3), [33.33, 33.33, 33.34]);
      for (var n = 1; n <= combinedMaxPayers; n++) {
        final sum = equalPercents(n).fold<double>(0, (a, b) => a + b);
        expect(sum, closeTo(100, 1e-9));
      }
    });

    test('no cent is lost', () {
      expect(splitByPercents(100, [1, 1, 1]), [33.33, 33.33, 33.34]);
      expect(splitByPercents(0.05, [50, 50]), [0.02, 0.03]);
      for (final total in [0.01, 10.01, 999.99, 1234567.89]) {
        for (final shares in [
          [70.0, 30.0],
          [33.33, 33.33, 33.34],
          [1.0, 1.0, 1.0, 1.0, 1.0, 1.0],
        ]) {
          final parts = splitByPercents(total, shares);
          final cents = parts.fold<int>(0, (a, b) => a + (b * 100).round());
          expect(cents, (total * 100).round());
        }
      }
      expect(splitByPercents(100, []), isEmpty);
    });

    test('problems are explained', () {
      CombinedPayer payer(String id, double percent) =>
          CombinedPayer(clientId: id, percent: percent);
      expect(splitProblem([payer('a', 50), payer('', 50)]), contains('каждой'));
      expect(
        splitProblem([payer('a', 50), payer('a', 50)]),
        contains('дважды'),
      );
      expect(splitProblem([payer('a', 0), payer('b', 100)]), contains('0%'));
      expect(splitProblem([payer('a', 50), payer('b', 40)]), contains('90%'));
      expect(splitProblem([payer('a', 33.33), payer('b', 66.67)]), isNull);
    });
  });

  group('report', () {
    test('shares follow hours or are equal', () {
      final packs = samplePacks();
      final byHours = combinedShares(packs, CombinedAllocation.hours, 'USD');
      expect([for (final s in byHours) s.total], [800, 285]);
      expect(byHours.first.percent, closeTo(72.46, 0.01));
      final equal = combinedShares(packs, CombinedAllocation.equal, 'USD');
      expect([for (final s in equal) s.total], [542.5, 542.5]);
    });

    test('people are grouped by rate and fixed-fee entries', () {
      final report = sampleReport();
      expect(
        [
          for (final p in report.people)
            (p.initials, p.title, p.hours, p.rate, p.amount, p.entries),
        ],
        unorderedEquals([
          ('АП', 'Partner', 3.0, 200.0, 600.0, null),
          ('BYU', 'Associate', 4.0, 100.0, 400.0, null),
          ('BYU', 'Associate', 0.0, 35.0, 35.0, 1),
        ]),
      );
      expect((report.totalFees, report.totalExpenses), (1035, 50));
      expect(report.total, 1085);
      expect(
        flatFeeTitle(flatFeeLines(report.projects.last.lines)),
        'My Mehnat',
      );
    });

    test('expenses stay with their project', () {
      final report = sampleReport();
      expect(projectExpenses(report, 0).single.description, 'Нотариус');
      expect(projectExpenses(report, 1), isEmpty);
    });

    test('mixed currencies are not summed', () {
      CombinedPack pack(String currency, {bool expense = false}) =>
          CombinedPack(
            project: alphaProject,
            time: [unbilled('t', currency: currency)],
            expenses: [if (expense) notary],
          );
      expect(
        combinedMoneyProblem([pack('USD'), pack('EUR')], 'USD'),
        contains('USD, EUR'),
      );
      expect(
        combinedMoneyProblem([pack('EUR', expense: true)], 'EUR'),
        contains('EUR'),
      );
      expect(combinedMoneyProblem([pack('USD', expense: true)], 'USD'), isNull);
    });

    test('initials come from the profile or from the name', () {
      expect(personInitials('byu', 'Борис Юрист'), 'BYU');
      expect(personInitials('', 'Анна Мария Партнёр'), 'АП');
      expect(personInitials('', ''), '—');
    });

    test('only a full signature that covers the period counts', () {
      final signed = confirmation('c1', status: 'fully_confirmed');
      expect(
        ttConfirmedCovering([signed], 'p1', '2026-12-05', '2026-12-20'),
        signed,
      );
      expect(
        ttConfirmedCovering([signed], 'p1', '2026-11-30', '2026-12-20'),
        isNull,
      );
      expect(
        ttConfirmedCovering(
          [confirmation('c2')],
          'p1',
          '2026-12-05',
          '2026-12-20',
        ),
        isNull,
      );
    });
  });

  group('document', () {
    test('report survives saving and reading', () {
      for (final layout in CombinedLayout.values) {
        final report = sampleReport(layout: layout);
        final read = parseInvoiceDocument(
          jsonDecode(
            jsonEncode({
              'v': 1,
              'reportLayout': 'combined',
              'combinedReport': combinedReportJson(report),
            }),
          ),
        )!.combined!;
        expect(combinedReportJson(read), combinedReportJson(report));
        expect(read.layout, layout);
      }
    });

    test('texts are read, a foreign version is not', () {
      final document = parseInvoiceDocument({
        'v': 1,
        'manual': true,
        'legal': {
          'invoiceNumber': 77,
          'thanksLine': ' ',
          'paymentDisclaimerHidden': true,
          'serviceLines': [
            {'description': 'First', 'amountFormatted': 'USD 1.00'},
            {'description': ''},
          ],
        },
        'cover': {
          'coverLanguage': 'RU',
          'recipientCompany': 'Alpha',
          'recipientAddressLines': ['London', ''],
        },
      })!;
      expect(document.legal, {'invoiceNumber': '77'});
      expect(document.services, const [
        InvoiceServiceLine('First', 'USD 1.00'),
      ]);
      expect((document.manual, document.withoutDisclaimer), (true, true));
      expect((document.russian, document.company), (true, 'Alpha'));
      expect(document.address, ['London']);
      expect(document.combined, isNull);
      final full = parseInvoiceDocument({
        'v': 1,
        'manual': true,
        'cover': {'attentionName': 'Ms. Green', 'introParagraphOverride': null},
        'timeReport': {
          'currency': 'usd',
          'detailSlots': [
            {'date': '10.12.2026', 'hourlyRate': 'USD 200.00'},
            {'date': '', 'hourlyRate': ''},
          ],
          'summarySlots': [
            {'initials': 'ANL', 'totalPrice': 'USD 400.00'},
          ],
          'reportTitle': 'Own title',
        },
        'showServiceInitiatorName': true,
        'includedPageKeys': ['cover', 'tr:0', 'tr:1', 'bad'],
      })!;
      expect(full.cover, {'attentionName': 'Ms. Green'});
      expect(full.timeReport!.currency, 'USD');
      expect(full.timeReport!.time.single.rate, 'USD 200.00');
      expect(full.timeReport!.people.single.amount, 'USD 400.00');
      expect(full.timeReport!.title, 'Own title');
      expect(full.initiators, isTrue);
      expect(full.parts, {InvoicePart.letter, InvoicePart.report});
      expect(
        parseInvoiceDocument({
          'v': 1,
          'timeReport': <String, Object>{},
        })!.timeReport,
        isNull,
      );
      expect(parseInvoiceDocument({'v': 2}), isNull);
      expect(parseInvoiceDocument(null), isNull);
    });
  });

  group('gateway', () {
    late List<http.Request> requests;
    late Object? Function(http.Request request) answer;

    TtInvoicesGateway gateway() => TtInvoicesGateway(
      ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://example.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          return http.Response.bytes(
            utf8.encode(jsonEncode(answer(request))),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );

    setUp(() {
      requests = [];
      answer = (_) => const {'id': 'i9'};
    });

    CombinedDraft draft({bool main = true}) => CombinedDraft(
      clientId: 'k1',
      issueDate: '2026-12-18',
      dueDate: '2027-01-17',
      currency: 'USD',
      amount: 1085,
      serviceDescription: 'Fees',
      clientNote: 'note',
      internalNote: 'internal',
      periodFrom: '2026-12-01',
      periodTo: '2026-12-31',
      timeIds: const ['t1'],
      expenseIds: const ['e1'],
      main: main,
    );

    test('main invoice closes time and expenses', () async {
      final invoice = await gateway().createCombined(draft());
      expect(invoice.id, 'i9');
      expect(requests.single.method, 'POST');
      final body = jsonDecode(requests.single.body) as Map;
      expect(body, isNot(contains('projectId')));
      expect(body['timeEntryIds'], ['t1']);
      expect(body['expenseIds'], ['e1']);
      expect(body['skipPartnerInvoiceConfirmation'], true);
      expect(body['deferPartnerConfirmation'], true);
      expect(body['billedIncludesExpenses'], true);
      expect(body['billedAmount'], 1085);
      expect(body['invoiceNumber'], isNull);
    });

    test('part of the split has only an amount', () async {
      await gateway().createCombined(draft(main: false));
      final body = jsonDecode(requests.single.body) as Map;
      for (final key in [
        'timeEntryIds',
        'expenseIds',
        'billedIncludesExpenses',
        'partnerBillingPeriodFrom',
      ]) {
        expect(body, isNot(contains(key)));
      }
      expect(body['billedAmount'], 1085);
    });

    test('report is saved to the invoice', () async {
      await gateway().saveCombinedReport('i 1', sampleReport());
      final request = requests.single;
      expect(request.method, 'PATCH');
      expect(request.url.path, endsWith('/invoices/i%201'));
      final overrides =
          (jsonDecode(request.body) as Map)['documentOverrides'] as Map;
      expect((overrides['v'], overrides['reportLayout']), (1, 'combined'));
      expect((overrides['combinedReport'] as Map)['totalFees'], 1035);
    });
  });

  group('templates store', () {
    Future<TtCombinedTemplatesStore> store([
      Map<String, Object> values = const {},
    ]) async {
      SharedPreferences.setMockInitialValues(values);
      return TtCombinedTemplatesStore(await SharedPreferences.getInstance());
    }

    test('templates are kept', () async {
      final templates = await store();
      expect(templates.read(), isEmpty);
      await templates.write(const [_template]);
      expect(templates.read(), const [_template]);
    });

    test('damaged data is ignored', () async {
      const key = 'tt_combined_invoice_templates_v1';
      expect((await store({key: '{oops'})).read(), isEmpty);
      expect(
        (await store({key: '[1,{"id":"a"},{"id":"b","name":"B"}]'})).read(),
        const [
          CombinedTemplate(id: 'b', name: 'B', payerId: '', projectIds: []),
        ],
      );
    });
  });

  group('cubit', () {
    late FakeInvoices invoices;
    late FakeReports reports;
    late MemoryTemplates templates;
    late TtCombinedInvoiceCubit cubit;

    setUp(() async {
      invoices = FakeInvoices(
        directory: const TtInvoiceDirectory(
          clients: [
            TtInvoiceClient(id: 'k1', name: 'Акме Групп', currency: 'USD'),
            TtInvoiceClient(id: 'k2', name: 'Бета Инвест', currency: 'USD'),
          ],
          projects: [alphaProject, retainerProject],
        ),
      );
      invoices.timeOf['p1'] = [unbilled('t1', amount: 600)];
      invoices.timeOf['p2'] = [unbilled('t3', userId: 2, amount: 250)];
      invoices.expensesOf['p1'] = const [notary];
      invoices.expensesOf['p2'] = const [];
      reports = FakeReports()
        ..confirmed = [
          confirmation('c1', status: 'fully_confirmed'),
          confirmation('c2', projectId: 'p2', status: 'fully_confirmed'),
        ];
      templates = MemoryTemplates();
      cubit = TtCombinedInvoiceCubit(
        invoices: invoices,
        reports: reports,
        templates: templates,
        today: reportsToday,
      );
      await cubit.start();
    });

    tearDown(() => cubit.close());

    Future<void> ready() async {
      cubit
        ..setPayer(0, 'k1')
        ..setProjects(['p1', 'p2']);
      await cubit.loadLines();
    }

    test('one invoice for several projects', () async {
      await ready();
      expect((cubit.state.total, cubit.state.problem), (900, null));
      await cubit.submit(number: ' 77 ', feeTitle: 'Fees in December');
      final draft = invoices.combined.single;
      expect((draft.clientId, draft.amount, draft.number), ('k1', 900, '77'));
      expect(draft.timeIds, ['t1', 't3']);
      expect(draft.expenseIds, ['e1']);
      expect(draft.serviceDescription, 'Fees in December');
      expect(draft.clientNote, contains('Shared amounts'));
      expect(invoices.attached['c1']!.total, 900);
      expect(cubit.state.outcome, const CombinedOutcome(id: 'c1'));
      expect(
        invoices.calls,
        contains((
          'rates',
          'USD',
          '2026-12-01 2026-12-12 2026-12-18 2026-12-31',
        )),
      );
    });

    test('split closes hours only once', () async {
      cubit.addPayer();
      await ready();
      cubit
        ..setPayer(1, 'k2')
        ..setPercent(0, '70')
        ..setPercent(1, '30');
      await cubit.submit();
      final [first, second] = invoices.combined;
      expect((first.amount, second.amount), (630, 270));
      expect(first.timeIds, isNotEmpty);
      expect(second.main, isFalse);
      expect([...second.timeIds, ...second.expenseIds], isEmpty);
      expect(second.internalNote, contains('Акме Групп'));
      expect(invoices.attached.keys, ['c1', 'c2']);
      expect(cubit.state.outcome!.count, 2);
    });

    test('failed part is reported with its amount', () async {
      invoices.brokenClients.add('k2');
      cubit.addPayer();
      await ready();
      cubit.setPayer(1, 'k2');
      await cubit.submit();
      final outcome = cubit.state.outcome!;
      expect((outcome.id, outcome.count), ('c1', 1));
      expect(outcome.problems.single, contains('USD 450.00 не создан'));
    });

    test('report is saved again once, then the user is told', () async {
      await ready();
      invoices.attachFailures = 1;
      await cubit.submit();
      expect(cubit.state.outcome!.problems, isEmpty);
      invoices.attachFailures = 2;
      await cubit.submit();
      expect(cubit.state.outcome!.problems.single, contains('не сохранился'));
    });

    test('unsigned project blocks the invoice until the exception', () async {
      reports.confirmed = [confirmation('c1', status: 'fully_confirmed')];
      await ready();
      expect(cubit.state.unsigned, ['Абонентское сопровождение']);
      await cubit.submit();
      expect(invoices.combined, isEmpty);
      expect(cubit.state.message, contains('подписаны'));
      cubit.setSkipOnce(true);
      expect(cubit.state.packs, isNull);
      await cubit.loadLines();
      await cubit.submit();
      expect(invoices.combined, hasLength(1));
    });

    test('signature taken back before creation stops it', () async {
      await ready();
      reports.confirmed = [];
      await cubit.submit();
      expect(invoices.combined, isEmpty);
      expect(cubit.state.unsigned, hasLength(2));
    });

    test('entries outside the signed report are left out', () async {
      reports.confirmed = [
        for (final id in ['p1', 'p2'])
          confirmation(
            id,
            projectId: id,
            status: 'fully_confirmed',
            snapshotId: 's-$id',
          ),
      ];
      invoices.signedIds = const {'t1'};
      await ready();
      expect(cubit.state.leftOut, 1);
      await cubit.submit();
      expect(invoices.combined.single.timeIds, ['t1']);
    });

    test('failed project does not vanish from the invoice', () async {
      invoices.brokenProjects.add('p2');
      await ready();
      expect(cubit.state.failures.single, contains('Абонентское'));
      await cubit.submit();
      expect(invoices.combined, isEmpty);
      expect(cubit.state.message, contains('не загрузилась'));
    });

    test('unpaid expenses block the invoice', () async {
      await ready();
      invoices.blocking = const [
        TtBlockingExpense(id: 'e7', status: 'approved', amountUzs: 1),
      ];
      await cubit.submit();
      expect(invoices.combined, isEmpty);
      expect(cubit.state.unpaid, hasLength(2));
    });

    test('mixed currencies block the invoice', () async {
      invoices.timeOf['p2'] = [unbilled('t3', currency: 'EUR')];
      await ready();
      await cubit.submit();
      expect(invoices.combined, isEmpty);
      expect(cubit.state.message, contains('разных валютах'));
    });

    test('taken number is explained', () async {
      await ready();
      invoices.actionError = const ServerException('409: already exists');
      await cubit.submit(number: '77');
      expect(cubit.state.message, contains('другой номер'));
      expect(cubit.state.submitting, isFalse);
    });

    test('new choice drops loaded hours', () async {
      await ready();
      cubit.setPeriod('2026-12-05', '2026-12-20');
      expect(cubit.state.packs, isNull);
      expect(cubit.state.problem, 'Сначала загрузите часы');
    });

    test('signed projects bring their period', () {
      reports.confirmed.clear();
      cubit.setProjects(['p1', 'p2'], confirmedPeriod: true);
      expect((cubit.state.from, cubit.state.to), ('2026-12-01', '2026-12-31'));
    });

    test('template restores the form without closed projects', () async {
      templates.items = const [_template];
      await cubit.start();
      cubit.applyTemplate('x');
      final state = cubit.state;
      expect(state.projectIds, ['p1', 'p2']);
      expect([for (final p in state.payers) p.percent], [70, 30]);
      expect(
        (state.allocation, state.layout, state.feeTitle),
        (CombinedAllocation.equal, CombinedLayout.perProject, 'Fees'),
      );
      expect(state.evenSplit, isFalse);
      expect(state.message, contains('пропущены: 1'));
    });

    test('template with the same name is replaced', () async {
      cubit
        ..setPayer(0, 'k1')
        ..setProjects(['p1']);
      await cubit.saveTemplate('Холдинг', 'A');
      cubit.setProjects(['p1', 'p2']);
      await cubit.saveTemplate(' Холдинг ', 'B');
      expect(templates.items.single.projectIds, ['p1', 'p2']);
      expect(templates.items.single.feeTitle, 'B');
      await cubit.removeTemplate(templates.items.single.id);
      expect(templates.items, isEmpty);
      expect(cubit.state.templateId, isEmpty);
    });
  });
}
