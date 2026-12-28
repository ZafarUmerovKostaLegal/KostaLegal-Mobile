import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_combined_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice_document.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_time_report.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_invoice_letter.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_time_report_logic.dart';

const people = [
  CombinedStaff(
    id: 1,
    name: 'Anna Lee',
    initials: 'ANL',
    position: 'Associate',
  ),
  CombinedStaff(
    id: 2,
    name: 'Maxim Dogonkin',
    initials: 'MD',
    position: 'Partner',
  ),
];

TtInvoiceLine work(
  String id, {
  int author = 1,
  double hours = 2,
  double rate = 200,
  double? total,
  double? source,
  String date = '2026-12-10',
  String task = 'Drafting',
  String note = 'Share purchase agreement',
}) => TtInvoiceLine(
  id: id,
  kind: TtInvoiceLineKind.time,
  authorId: author,
  quantity: hours,
  unitAmount: rate,
  total: total ?? hours * rate,
  sourceAmount: source,
  workDate: date,
  taskName: task,
  description: note,
);

const notary = TtInvoiceLine(
  id: 'x',
  kind: TtInvoiceLineKind.expense,
  description: 'Notary',
  total: 50,
  expenseId: 'e1',
);

TtInvoice bill(List<TtInvoiceLine> lines, {TtInvoiceDocument? document}) =>
    TtInvoice(
      id: 'i1',
      clientId: 'c1',
      issueDate: '2026-12-18',
      currency: 'USD',
      total: lines.fold(0, (sum, line) => sum + line.total),
      lines: lines,
      document: document,
    );

TimeReport build(
  List<TtInvoiceLine> lines, {
  bool russian = false,
  Map<String, String> dates = const {'e1': '2026-12-12'},
}) => buildTimeReport(
  bill(lines),
  staff: people,
  expenseDates: dates,
  russian: russian,
);

const savedReport = TimeReport(
  currency: 'USD',
  time: [
    TimeReportRow(
      date: '10.12.2026',
      initials: 'ANL',
      task: 'Drafting',
      description: 'Edited by hand',
      hours: '2,00',
      rate: 'USD 200.00',
      amount: 'USD 400.00',
    ),
  ],
  expenses: [
    TimeReportRow(
      date: '12.12.2026',
      description: 'Notary, edited',
      amount: 'USD 45.00',
    ),
  ],
  people: [
    TimeReportPerson(
      initials: 'ANL',
      name: 'Anna Lee',
      title: 'Associate',
      hours: '2,00',
      rate: 'USD 200.00',
      amount: 'USD 400.00',
    ),
  ],
  timeHours: '2,00',
  timeAmount: 'USD 400.00',
  expensesAmount: 'USD 45.00',
  totalHours: '2,00',
  totalAmount: 'USD 400.00',
);

void main() {
  group('live report', () {
    test('groups work, fees and expenses with their totals', () {
      final report = build([
        work('1'),
        work('2', author: 2, hours: 1.5, rate: 400),
        work(
          '3',
          hours: 0.5,
          rate: 70,
          task: 'My mehnat registration',
          note: 'Registration',
        ),
        const TtInvoiceLine(
          id: 'f',
          kind: TtInvoiceLineKind.fixedFee,
          description: 'Fixed fee',
          total: 300,
        ),
        notary,
      ]);
      expect([for (final r in report.time) r.initials], ['ANL', 'MD']);
      expect(report.time.first.hours, '2,00');
      expect(report.time.first.rate, 'USD 200.00');
      expect(report.time.first.date, '10.12.2026');
      expect(report.timeHours, '3,50');
      expect(report.timeAmount, 'USD 1,000.00');
      expect(report.mehnat.single.description, 'Registration');
      expect(report.mehnatAmount, 'USD 35.00');
      expect(fixedFeeScope(report.fixedFees.single), 'Other');
      expect(report.fixedFeesAmount, 'USD 300.00');
      expect(report.expenses.single.date, '12.12.2026');
      expect(report.expensesAmount, 'USD 50.00');
      expect(report.totalHours, '4,00');
      expect(report.totalAmount, 'USD 1,335.00');
    });

    test('summary goes by seniority and splits different rates', () {
      final report = build([
        work('1'),
        work('2', hours: 1, rate: 250),
        work('3', author: 2, hours: 1, rate: 400),
        const TtInvoiceLine(
          id: 'm',
          kind: TtInvoiceLineKind.manual,
          description: 'Discount',
          total: -100,
        ),
      ]);
      expect(
        [for (final p in report.people) (p.name, p.title, p.hours, p.rate)],
        [
          ('Maxim Dogonkin', 'Partner', '1,00', 'USD 400.00'),
          ('Anna Lee', 'Associate', '1,00', 'USD 250.00'),
          ('Anna Lee', '', '2,00', 'USD 200.00'),
          ('Other charges', '—', '', '—'),
        ],
      );
      expect(report.people.last.amount, '−USD 100.00');
      expect(report.totalAmount, 'USD 950.00');
    });

    test('rate matches the hours that are shown', () {
      final row = build([
        work('1', hours: 0.3333, rate: 300.03, total: 100),
      ]).time.single;
      expect(row.hours, '0,33');
      expect(row.rate, 'USD 303.03');
    });

    test('billed amount replaced by hand keeps the worked amounts', () {
      final report = build([
        work('1', total: 0, source: 400),
        const TtInvoiceLine(
          id: 'm',
          kind: TtInvoiceLineKind.manual,
          description: 'Agreed amount',
          total: 1000,
        ),
      ]);
      expect(report.time.single.amount, 'USD 400.00');
      expect(report.totalAmount, 'USD 400.00');
    });

    test('task that repeats the note is hidden, notes lose the task line', () {
      final report = build([
        work('1', task: 'Call with client', note: 'Call with client'),
        work('2', note: 'Drafting\nLease  agreement\nAnnex'),
      ]);
      expect(report.time.first.task, isEmpty);
      expect(report.time.last.task, 'Drafting');
      expect(report.time.last.description, 'Lease agreement Annex');
    });

    test('russian report translates tasks', () {
      final report = build([work('1'), notary], russian: true);
      expect(report.time.single.task, 'Подготовка документов');
      expect(report.expenses.single.task, 'Расход');
      expect(localizeReportTask('Встречи', russian: false), 'Meetings');
      expect(localizeReportTask('Своя задача', russian: false), 'Своя задача');
    });

    test('unknown expense date is a dash', () {
      expect(build([notary], dates: const {}).expenses.single.date, '—');
    });
  });

  group('saved report', () {
    TimeReport resolve(TtInvoiceDocument document) => invoiceTimeReport(
      bill([work('1', note: 'From the server'), notary], document: document),
      staff: people,
      expenseDates: const {'e1': '2026-12-12'},
    );

    test('manual document is printed as saved, expenses follow the bill', () {
      final report = resolve(
        const TtInvoiceDocument(manual: true, timeReport: savedReport),
      );
      expect(report.time.single.description, 'Edited by hand');
      expect(report.expenses.single.description, 'Notary, edited');
      expect(report.expenses.single.amount, 'USD 50.00');
      expect(report.expensesAmount, 'USD 50.00');
    });

    test('old document gives only the wording', () {
      final report = resolve(const TtInvoiceDocument(timeReport: savedReport));
      expect(report.time.single.description, 'Edited by hand');
      expect(report.expenses.single.amount, 'USD 50.00');
    });

    test('empty saved report is rebuilt', () {
      final report = resolve(
        const TtInvoiceDocument(
          manual: true,
          timeReport: TimeReport(currency: 'USD'),
        ),
      );
      expect(report.time.single.description, 'From the server');
    });

    test('live data is requested only when needed', () {
      bool live(TtInvoiceDocument? document) =>
          needsLiveReport(bill(const [], document: document));
      expect(live(null), isTrue);
      expect(live(const TtInvoiceDocument(timeReport: savedReport)), isTrue);
      expect(
        live(const TtInvoiceDocument(manual: true, timeReport: savedReport)),
        isFalse,
      );
      expect(
        live(
          const TtInvoiceDocument(
            combined: CombinedReport(feeTitle: 'F', currency: 'USD'),
          ),
        ),
        isFalse,
      );
    });

    test('broken rates are repaired and equal people are joined', () {
      const row = TimeReportRow(
        date: '10.12.2026',
        initials: 'ANL',
        hours: '0,33',
        rate: 'USD 300.03',
        amount: 'USD 100.00',
      );
      const person = TimeReportPerson(
        initials: 'ANL',
        name: 'Anna Lee',
        hours: '0,33',
        rate: 'USD 300.03',
        amount: 'USD 100.00',
      );
      final report = repairReportRates(
        const TimeReport(
          currency: 'USD',
          time: [row, row],
          people: [person, person],
        ),
      );
      expect(report.time.first.rate, 'USD 303.03');
      expect(report.people.single.hours, '0,66');
      expect(report.people.single.amount, 'USD 200.00');
      expect(repairReportRates(savedReport), same(savedReport));
    });

    test('mehnat and fixed fee leave the main table', () {
      final report = settleTimeReport(
        const TimeReport(
          currency: 'USD',
          time: [
            TimeReportRow(
              initials: 'ANL',
              task: 'Drafting',
              hours: '1,00',
              amount: 'USD 200.00',
            ),
            TimeReportRow(
              initials: 'ANL',
              task: 'My mehnat registration',
              amount: 'USD 35.00',
            ),
            TimeReportRow(
              date: '—',
              initials: '—',
              description: 'Fixed fee',
              amount: 'USD 300.00',
            ),
          ],
          timeAmount: 'USD 535.00',
        ),
      );
      expect(report.time.single.task, 'Drafting');
      expect(report.timeAmount, 'USD 200.00');
      expect(report.mehnatAmount, 'USD 35.00');
      expect(report.fixedFeesAmount, 'USD 300.00');
    });
  });

  group('title', () {
    String title(TimeReport report, {bool russian = false}) =>
        timeReportTitle(report, period: 'March 2026', russian: russian);

    test('lists only the months with work', () {
      final report = build([work('1', date: '2026-10-01'), work('2')]);
      expect(
        title(report),
        'TIME REPORT FOR SERVICES PROVIDED IN OCTOBER AND DECEMBER 2026',
      );
      expect(title(const TimeReport(currency: 'USD')), endsWith('MARCH 2026'));
      expect(
        title(build([work('1')]), russian: true),
        'ОТЧЁТ О ВРЕМЕНИ ЗА УСЛУГИ, ОКАЗАННЫЕ В ДЕКАБРЕ 2026 ГОДА',
      );
    });

    test('own title stays, a stale generated one is replaced', () {
      final report = build([work('1')]);
      expect(title(report.copyWith(title: 'My title')), 'My title');
      expect(
        title(
          report.copyWith(
            title: 'TIME REPORT FOR SERVICES PROVIDED IN MAY 2026',
          ),
        ),
        endsWith('DECEMBER 2026'),
      );
    });
  });

  test('initiator is the text after the last mark', () {
    expect(splitInitiator('Call / Ivan'), (note: 'Call', name: 'Ivan'));
    expect(splitInitiator('a/b * Olga'), (note: 'a/b', name: 'Olga'));
    expect(splitInitiator('No name /'), (note: 'No name /', name: ''));
    expect(splitInitiator('Plain'), (note: 'Plain', name: ''));
  });

  test('numbers are read in both notations', () {
    expect(reportNumber('USD 1,234.50'), 1234.5);
    expect(reportNumber('−USD 12.00'), -12);
    expect(reportNumber('1\u00A0234,50'), 1234.5);
    expect(reportNumber('—'), 0);
  });

  group('letter', () {
    test('english letter by default', () {
      final letter = invoiceLetter(
        bill([work('1')]),
        clientName: 'Alpha Group',
        clientAddress: '1 Navoi, Tashkent, 100000',
        contactName: 'Ivan Lee',
      );
      expect(letter.date, 'December 18, 2026');
      expect(letter.companyAddress, ['1 Navoi', 'Tashkent, 100000']);
      expect(letter.attention, 'Attention: Ivan Lee');
      expect(letter.greeting, 'Dear Ivan Lee,');
      expect(letter.paragraphs.first, contains('«Alpha Group»'));
      expect(
        letter.paragraphs.last,
        endsWith('in December 2026 for the total amount of USD 400.00.'),
      );
      expect(letter.signatory, defaultSignatory);
      expect(letter.signatoryTitle, 'Partner');
    });

    test('russian letter shows what is missing', () {
      final letter = invoiceLetter(bill([work('1')]), russianRecords: true);
      expect(letter.date, '18 декабря 2026 г.');
      expect(letter.companyAddress, ['Полный адрес']);
      expect(letter.greeting, 'Уважаемый(ая) г-н/г-жа Имя Фамилия,');
      expect(letter.closing, 'С уважением,');
      expect(
        invoiceLetter(
          bill([work('1')]),
          russianRecords: true,
          russian: false,
        ).closing,
        'Kind regards,',
      );
    });

    test('saved texts win, the old total is replaced', () {
      final letter = invoiceLetter(
        bill(
          [work('1')],
          document: const TtInvoiceDocument(
            manual: true,
            address: ['London'],
            cover: {
              'letterDateDisplay': 'June 1, 2026',
              'attentionName': 'Ms. Green',
              'salutation': 'Hello',
              'totalFormatted': 'USD 390.00',
              'invoiceParagraphOverride': 'Pay USD 390.00 or USD 400.01.',
              'signatoryName': 'Nail Hassanov',
              'signatoryInitials': 'NFH',
            },
          ),
        ),
        clientName: 'Alpha',
      );
      expect(letter.date, 'June 1, 2026');
      expect(letter.greeting, 'Hello Ms. Green,');
      expect(letter.companyAddress, ['London']);
      expect(letter.paragraphs.last, 'Pay USD 400.00 or USD 400.00.');
      expect(letter.signatory.code, 'NFH');
    });

    test('signatory comes from the project partner', () {
      expect(
        projectSignatory(const {2}, people),
        const InvoiceSignatory(name: 'Maxim Dogonkin', code: 'MAD'),
      );
      expect(projectSignatory(const {}, people), defaultSignatory);
      expect(invoiceSignatory(name: 'Vazgen S. Grigoryan').code, 'VBG');
      expect(invoiceSignatory(name: 'Olga Kim').code, isEmpty);
    });
  });
}
