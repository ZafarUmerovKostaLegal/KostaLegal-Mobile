import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_invoices_gateway.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

const _base = '/api/v1/time-tracking/invoices';

void main() {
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
    now: () => DateTime(2026, 12, 18),
  );

  setUp(() {
    requests = [];
    answer = (_) => const <String, Object?>{};
  });

  Object? sent() => jsonDecode(requests.single.body);

  test('draft list sends filters and reads totals', () async {
    answer = (_) => {
      'items': [
        {
          'id': 'i1',
          'clientId': 'k1',
          'invoiceNumber': 'INV-1',
          'status': 'draft',
          'currency': 'usd',
          'totalAmount': '1200.50',
        },
        {'clientId': 'without id'},
      ],
      'totalCount': 7,
      'partnerConfirmationBlocked': true,
    };
    final page = await gateway().listDrafts(
      const TtInvoiceFilters(
        projectId: 'p1',
        dateFrom: '2026-12-01',
        dateTo: '2026-12-31',
      ),
      offset: 50,
    );
    expect((page.total, page.blocked), (7, true));
    expect(page.items.single.total, 1200.5);
    expect(page.items.single.currency, 'USD');
    final query = requests.single.url.queryParameters;
    expect(query['status'], 'draft');
    expect(query['offset'], '50');
    expect(query['partnerBillingProjectId'], 'p1');
    expect(query['partnerBillingPeriodTo'], '2026-12-31');
    expect(query.containsKey('clientId'), isFalse);
  });

  test('invoice card reads lines, payments and balance', () async {
    answer = (_) => {
      'id': 'i1',
      'client_id': 'k1',
      'status': 'partial_paid',
      'currency': 'USD',
      'totalAmount': 1000,
      'amountPaid': 0,
      'bankCommission': 10,
      'requiresPaymentConfirmationDocument': true,
      'lines': [
        {
          'id': 'l1',
          'lineKind': 'fixed_fee',
          'lineTotal': '300',
          'description': 'Плата',
        },
      ],
      'payments': [
        {'id': 'x', 'amount': '250.25', 'paidAt': '2026-12-18T09:00:00Z'},
      ],
    };
    final invoice = await gateway().getInvoice('i/1');
    expect(requests.single.url.path, '$_base/i%2F1');
    expect((invoice.paid, invoice.balance), (250.25, 739.75));
    expect(invoice.lines.single.kind, TtInvoiceLineKind.fixedFee);
    expect(invoice.needsPaymentDocument, isTrue);
  });

  test('directory marks closed projects', () async {
    answer = (request) => request.url.path.endsWith('/clients')
        ? [
            {'id': 'k2', 'name': 'Бета'},
            {'id': 'k1', 'name': 'акме', 'currency': 'usd'},
          ]
        : [
            {'id': 'p1', 'clientId': 'k1', 'name': 'А'},
            {
              'id': 'p2',
              'clientId': 'k1',
              'name': 'Б',
              'endDate': '2026-12-17',
            },
            {'id': 'p3', 'clientId': 'k1', 'name': 'В', 'isArchived': true},
            {
              'id': 'p4',
              'clientId': 'k1',
              'name': 'Г',
              'skipPartnerInvoiceConfirmation': true,
              'extraFixedFeeAmount': '500',
            },
          ];
    final directory = await gateway().loadDirectory();
    expect(directory.clients.map((c) => c.id), ['k1', 'k2']);
    expect(directory.projects.map((p) => p.closed), [false, true, true, false]);
    expect(directory.project('p4')?.extraFee, 500);
    expect(directory.project('p4')?.skipsConfirmation, isTrue);
  });

  test('invoice from time sends the picked entries', () async {
    answer = (_) => {'id': 'new', 'clientId': 'k1'};
    final created = await gateway().create(
      const TtInvoiceDraft(
        clientId: 'k1',
        projectId: 'p1',
        issueDate: '2026-12-18',
        dueDate: '2027-01-17',
        currency: 'USD',
        timeIds: ['t1'],
        periodFrom: '2026-12-01',
        periodTo: '2026-12-31',
        extraFee: 500,
        extraFeeDescription: 'Плата',
      ),
    );
    expect(created.id, 'new');
    expect(sent(), {
      'clientId': 'k1',
      'projectId': 'p1',
      'issueDate': '2026-12-18',
      'dueDate': '2027-01-17',
      'currency': 'USD',
      'timeEntryIds': ['t1'],
      'expenseIds': <String>[],
      'partnerBillingPeriodFrom': '2026-12-01',
      'partnerBillingPeriodTo': '2026-12-31',
      'extraFixedFeeAmount': 500,
      'extraFixedFeeDescription': 'Плата',
    });
  });

  test('own amount sends services with their sum', () async {
    answer = (_) => {'id': 'new', 'clientId': 'k1'};
    await gateway().create(
      const TtInvoiceDraft(
        clientId: 'k1',
        projectId: 'p1',
        issueDate: '2026-12-18',
        dueDate: '2027-01-17',
        skipConfirmation: true,
        services: [
          TtServiceLine(description: 'Первый', amount: 100.1),
          TtServiceLine(description: 'Второй', amount: 200.2),
        ],
      ),
    );
    final body = sent()! as Map;
    expect(body['billedAmount'], 300.3);
    expect(body['serviceDescription'], 'Первый');
    expect(body['billedServiceLines'], hasLength(2));
    expect(body['skipPartnerInvoiceConfirmation'], isTrue);
    expect(body['deferPartnerConfirmation'], isTrue);
    expect(body.containsKey('timeEntryIds'), isFalse);
  });

  test('status actions call their endpoints', () async {
    final api = gateway();
    await api.markSent('i1');
    await api.unsend('i1');
    await api.markViewed('i1');
    await api.cancel('i1');
    await api.restore('i1');
    await api.delete('i1');
    expect(requests.map((r) => '${r.method} ${r.url.path}'), [
      'POST $_base/i1/send',
      'POST $_base/i1/unsend',
      'POST $_base/i1/mark-viewed',
      'POST $_base/i1/cancel',
      'POST $_base/i1/restore',
      'DELETE $_base/i1',
    ]);
  });

  test('amount is saved as a plain number', () async {
    answer = (_) => {'id': 'i1', 'totalAmount': 5, 'pdfTotalAmount': 4};
    final api = gateway();
    final saved = await api.saveAmount('i1', 5);
    expect(jsonDecode(requests.single.body), {'amount': '5.00'});
    expect(requests.single.url.path, endsWith('/i1/amount'));
    expect((saved.total, saved.pdfTotal), (5, 4));
  });

  test('payment, notes, commission and registry status bodies', () async {
    final api = gateway();
    await api.pay('i1', const TtPaymentInput(amount: 10, note: 'Часть'));
    await api.pay('i1', const TtPaymentInput());
    await api.saveNote('i1', ' ', internal: false);
    await api.saveNote('i1', 'Важно', internal: true);
    await api.saveCommission('i1', 12.5);
    await api.saveCommission('i1', null);
    await api.setRegistryStatus('i1', 'Оплачен');
    await api.savePaymentDocument('i1', 'PP-1');
    expect(requests.map((r) => jsonDecode(r.body)), [
      {'amount': '10.00', 'note': 'Часть'},
      <String, Object?>{},
      {'clientNote': null},
      {'internalNote': 'Важно'},
      {'amount': '12.50'},
      {'amount': ''},
      {'status': 'Оплачен'},
      {'documentUrl': 'PP-1'},
    ]);
  });

  test('draft edit drops the description without a fee', () async {
    await gateway().edit(
      'i1',
      const TtInvoiceEdit(
        issueDate: '2026-12-18',
        dueDate: '2027-01-17',
        taxPercent: 12,
        tax2Percent: 0,
        discountPercent: 5,
        clientNote: '',
        internalNote: 'Заметка',
        extraFee: 0,
        extraFeeDescription: 'Плата',
      ),
    );
    final body = sent()! as Map;
    expect(requests.single.method, 'PATCH');
    expect(body['taxPercent'], 12);
    expect(body['clientNote'], isNull);
    expect(body['extraFixedFeeDescription'], isNull);
  });

  test('uploaded pdf may be missing', () async {
    answer = (_) => {'current': null};
    expect(await gateway().currentPdf('i1'), isNull);
    answer = (_) => {
      'current': {'id': 'f1', 'fileName': 'счёт.pdf', 'sizeBytes': 10},
    };
    expect((await gateway().currentPdf('i1'))?.fileName, 'счёт.pdf');
  });

  test('blocking expenses are collected from every page', () async {
    Map<String, Object?> row(int i, String status) => {
      'id': 'E$i',
      'projectId': 'p1',
      'status': status,
      'isReimbursable': true,
      'expenseType': 'transport',
      'amountUzs': '1000',
    };
    answer = (request) {
      final skip = int.parse(request.url.queryParameters['skip']!);
      return {
        'total': 201,
        'items': skip == 0
            ? [for (var i = 0; i < 200; i++) row(i, i == 3 ? 'draft' : 'paid')]
            : [row(200, 'approved')],
      };
    };
    final found = await gateway().blockingExpenses('p1');
    expect(found.map((e) => e.id), ['E3', 'E200']);
    expect(requests, hasLength(2));
  });

  test('expense dates are collected from every page', () async {
    answer = (request) {
      final skip = int.parse(request.url.queryParameters['skip']!);
      return {
        'total': 201,
        'items': [
          for (var i = skip; i < (skip == 0 ? 200 : 201); i++)
            {'id': 'E$i', 'expenseDate': '2026-12-12T00:00:00'},
        ],
      };
    };
    final dates = await gateway().expenseDates('p1');
    expect(dates, hasLength(201));
    expect(dates['E200'], '2026-12-12');
    expect(requests, hasLength(2));
  });

  test('signed entries skip voided, empty and summary rows', () async {
    answer = (_) => {
      'rows': [
        {
          'sourceType': 'time_entry',
          'sourceId': 't1',
          'data': {'hours': 2},
        },
        {
          'sourceType': 'time_entry',
          'sourceId': 't2',
          'data': {'hours': 0},
        },
        {
          'sourceType': 'time_entry',
          'sourceId': 't3',
          'data': {'hours': 1},
          'effective': {'hours': 1, 'isVoided': true},
        },
        {
          'sourceType': 'project_summary',
          'data': {'timeEntryId': 't4', 'hours': 3},
        },
      ],
    };
    expect(await gateway().confirmedEntryIds('s1'), {'t1'});
  });

  test('registry statistics keep partners with money', () async {
    answer = (_) => {
      'invoicedByCurrency': [
        {'currency': 'EUR', 'invoiced': 100},
        {'currency': 'USD', 'invoiced': '900'},
      ],
      'partnerMatrix': {
        'partners': [
          {
            'partner': 'AAA',
            'amounts': {'USD': 300, 'EUR': 0},
          },
          {
            'partner': 'VGB',
            'amounts': {'USD': 600},
          },
        ],
      },
    };
    final stats = await gateway().registryStatistics();
    expect(stats.map((s) => s.currency), ['USD', 'EUR']);
    expect(stats.first.partners.map((p) => p.partner), ['VGB', 'AAA']);
    expect(stats.last.partners, isEmpty);
  });
}
