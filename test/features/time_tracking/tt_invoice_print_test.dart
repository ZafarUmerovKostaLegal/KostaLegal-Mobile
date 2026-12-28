import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/time_tracking/data/export/tt_invoice_printer_impl.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_combined_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice_document.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice_print_options.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_invoice_print.dart';
import 'package:xml/xml.dart';

import 'tt_combined_test_support.dart';
import 'tt_firm_banks_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_projects_test_support.dart';

TtInvoice printed({
  TtInvoiceDocument? document,
  String currency = 'EUR',
  String projectId = 'deal',
  String from = '2026-12-01',
  String to = '2026-12-31',
  double tax = 0,
  String expenseId = '',
  List<TtInvoiceLine>? lines,
}) => TtInvoice(
  id: 'i1',
  clientId: 'alpha',
  projectId: projectId,
  number: 'INV-2026-0147',
  issueDate: '2026-12-18',
  dueDate: '2027-01-17',
  status: TtInvoiceStatus.draft,
  currency: currency,
  subtotal: 1850,
  total: 1850 + tax,
  balance: 1850 + tax,
  taxAmount: tax,
  periodFrom: from,
  periodTo: to,
  document: document,
  lines:
      lines ??
      [
        const TtInvoiceLine(
          id: 'l1',
          kind: TtInvoiceLineKind.time,
          total: 1600,
          authorId: 1,
          quantity: 8,
          unitAmount: 200,
        ),
        TtInvoiceLine(
          id: 'l2',
          kind: TtInvoiceLineKind.expense,
          total: 250,
          expenseId: expenseId,
        ),
      ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('invoice page text', () {
    test('english page is the default', () {
      final page = invoicePageText(
        printed(tax: 192),
        clientName: 'Alpha Group',
        clientAddress: '1 Navoi\n\nTashkent',
        projectName: 'Asset deal',
        bank: euroBank,
      );
      expect(page.number, 'INVOICE No. INV-2026-0147');
      expect(page.date, 'DECEMBER 18, 2026');
      expect(page.company, 'Alpha Group');
      expect(page.address, ['1 Navoi', 'Tashkent']);
      expect(page.caseLine, 'Asset deal');
      expect(page.services, const [
        InvoiceServiceLine(
          'Legal services rendered in December 2026',
          'EUR 1,600.00',
        ),
      ]);
      expect(
        [for (final row in page.totals) row.value],
        ['EUR 1,600.00', 'EUR 192.00', 'EUR 250.00'],
      );
      expect(page.due, (
        label: 'TOTAL DUE BY JANUARY 17, 2027',
        value: 'EUR 2,042.00',
      ));
      expect(page.firmName, isEmpty);
      expect(page.firmLines, [
        'Beneficiary: KOSTA LEGAL LF',
        'Bank: Kapital Bank',
        'AC (EUR): 2020 8000 1234',
        'SWIFT: KLEGEU22',
      ]);
    });

    test('russian project gets a russian page', () {
      final page = invoicePageText(
        printed(from: '2026-11-15'),
        russianRecords: true,
        bank: rubBank,
      );
      expect(page.number, 'СЧЁТ № INV-2026-0147');
      expect(page.date, '18 ДЕКАБРЯ 2026 Г.');
      expect(
        page.services.single.description,
        'Юридические услуги, оказанные в ноябре и декабре 2026 года',
      );
      expect(page.caseLine, 'Юридические услуги');
      expect(page.firmName, 'KOSTA LEGAL LF');
      expect(page.firmLines, contains('Р/с (руб.): 4070 1000 5678'));
      expect(page.disclaimer, startsWith('Оплата по настоящему счёту'));
    });

    test('saved texts win over the defaults', () {
      final page = invoicePageText(
        printed(
          document: const TtInvoiceDocument(
            manual: true,
            russian: false,
            withoutDisclaimer: true,
            company: 'Alpha Holding',
            address: ['London'],
            legal: {
              'invoiceNumber': '77',
              'issueDateDisplay': 'June 1, 2026',
              'bankName': 'Own Bank',
              'billToBik': '044',
              'billToSwift': '—',
              'caseDetailLine': 'Case 1',
            },
            services: [
              InvoiceServiceLine('First', 'EUR 100.00'),
              InvoiceServiceLine('Second', ''),
            ],
          ),
        ),
        russianRecords: true,
        clientName: 'Alpha Group',
        bank: euroBank,
      );
      expect(page.number, 'INVOICE No. 77');
      expect(page.date, 'JUNE 1, 2026');
      expect(page.company, 'Alpha Holding');
      expect(page.address, ['London']);
      expect(page.caseLine, 'Case 1');
      expect(page.payerBank, [(label: 'BIC', value: '044')]);
      expect(page.firmLines, contains('Bank: Own Bank'));
      expect(page.firmLines.join(), isNot(contains('Kapital')));
      expect([for (final s in page.services) s.amount], ['EUR 100.00', '']);
      expect(page.disclaimer, isEmpty);
    });

    test('issue date text is used only in a manual document', () {
      final page = invoicePageText(
        printed(
          document: const TtInvoiceDocument(
            legal: {'issueDateDisplay': 'June 1, 2026'},
            services: [InvoiceServiceLine('Only', '')],
          ),
        ),
      );
      expect(page.date, 'DECEMBER 18, 2026');
      expect(page.services.single.amount, 'EUR 1,600.00');
    });

    test('periods are written by months', () {
      expect(
        printPeriod('2026-12-01', '2026-12-31', russian: false),
        'December 2026',
      );
      expect(
        printPeriod('2026-10-05', '2026-12-01', russian: false),
        'October, November and December 2026',
      );
      expect(
        printPeriod('2025-12-01', '2026-01-31', russian: true),
        'декабре 2025 года и январе 2026 года',
      );
      expect(printPeriod('', '2026-02-10', russian: false), 'February 2026');
      expect(printPeriod('', '', russian: false), isEmpty);
    });

    test('money keeps cents and the sign', () {
      expect(printMoney(1234567.5, 'USD'), 'USD 1,234,567.50');
      expect(printMoney(-12, ''), '−USD 12.00');
      expect(printMoney(-0.001, 'USD'), 'USD 0.00');
    });
  });

  group('printer', () {
    late FakeProjects projects;
    late FakeFirmBanks banks;
    late FakeInvoices invoices;

    setUp(() {
      projects = FakeProjects();
      banks = FakeFirmBanks();
      invoices = FakeInvoices();
    });

    TtInvoicePrinterImpl printer() => TtInvoicePrinterImpl(
      projects: projects,
      banks: banks,
      invoices: invoices,
    );

    int pages(List<int> bytes) =>
        RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length;

    test('invoice alone is one page', () async {
      final file = await printer().invoice(
        printed(),
        options: const InvoicePrintOptions(parts: {InvoicePart.invoice}),
      );
      expect(file.name, 'Invoice_INV-2026-0147.pdf');
      expect(latin1.decode(file.bytes.take(4).toList()), '%PDF');
      expect(pages(file.bytes), 1);
      expect(projects.calls, contains('clients'));
    });

    test('whole document has the letter, the report and the bill', () async {
      invoices.people = const [
        CombinedStaff(id: 1, name: 'Anna Lee', position: 'Partner'),
      ];
      final whole = await printer().invoice(printed());
      expect(pages(whole.bytes), 3);
      final saved = await printer().invoice(
        printed(document: const TtInvoiceDocument(parts: {InvoicePart.report})),
      );
      expect(pages(saved.bytes), 1);
    });

    test('closed expenses leave the dates empty, other errors do not', () {
      TtInvoice bill() => printed(expenseId: 'e1');
      invoices.datesError = const ServerException('Нет доступа', 403);
      expect(printer().invoice(bill()), completes);
      final broken = FakeInvoices()
        ..datesError = const ServerException('Нет связи');
      expect(
        TtInvoicePrinterImpl(
          projects: projects,
          banks: banks,
          invoices: broken,
        ).invoice(bill()),
        throwsA(isA<ServerException>()),
      );
    });

    test('word file carries the same parts', () async {
      final file = await printer().invoice(
        printed(),
        format: InvoiceFileFormat.word,
        options: InvoicePrintOptions.saved(
          null,
        ).copyWith(russian: true, initiators: true),
      );
      expect(file.name, 'Invoice_INV-2026-0147.docx');
      final archive = ZipDecoder().decodeBytes(file.bytes);
      final body = utf8.decode(archive.findFile('word/document.xml')!.content);
      XmlDocument.parse(body);
      expect(body, contains('Вниманию'));
      expect(body, contains('КОНФИДЕНЦИАЛЬНО'));
      expect(body, contains('СЧЁТ № INV-2026-0147'));
      expect(body, contains('>Имя<'));
      expect(archive.findFile('word/media/signature.png'), isNotNull);
      expect(RegExp('w:type="page"').allMatches(body), hasLength(2));
    });

    test('nothing chosen to print is an error', () {
      expect(
        printer().invoice(
          printed(lines: const []),
          options: const InvoicePrintOptions(parts: {InvoicePart.report}),
        ),
        throwsA(isA<ServerException>()),
      );
    });

    test('missing bank details are an error, not a silent gap', () async {
      banks.error = const ServerException('Нет связи');
      await expectLater(
        printer().invoice(printed()),
        throwsA(isA<ServerException>()),
      );
    });

    test('saved bank details are not requested again', () async {
      banks.error = const ServerException('Нет связи');
      final file = await printer().invoice(
        printed(
          document: const TtInvoiceDocument(legal: {'bankName': 'Own Bank'}),
        ),
      );
      expect(pages(file.bytes), 3);
    });

    test('combined invoice carries the report', () async {
      final file = await printer().invoice(
        printed(
          projectId: '',
          document: TtInvoiceDocument(combined: sampleReport()),
        ),
      );
      expect(pages(file.bytes), greaterThan(1));
    });

    test('project layout starts a page for each project', () async {
      final file = await printer().report(
        sampleReport(layout: CombinedLayout.perProject),
      );
      expect(pages(file.bytes), 2);
    });

    test('expenses without hours still make a report', () async {
      final file = await printer().report(
        sampleReport(
          layout: CombinedLayout.perProject,
          packs: const [
            CombinedPack(project: alphaProject, expenses: [notary]),
          ],
        ),
      );
      expect(pages(file.bytes), 1);
    });

    test('long report with very long notes is split into pages', () async {
      final file = await printer().report(
        sampleReport(
          packs: [
            CombinedPack(
              project: alphaProject,
              time: [
                for (var i = 0; i < 120; i++)
                  unbilled('t$i', description: 'Review of documents ' * 12),
                unbilled('long', description: 'Very long note ' * 700),
              ],
            ),
          ],
        ),
      );
      expect(pages(file.bytes), greaterThan(5));
    });
  });
}
