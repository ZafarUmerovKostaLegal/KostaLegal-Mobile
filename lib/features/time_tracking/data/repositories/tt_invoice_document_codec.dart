import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/entities/tt_invoice_document.dart';
import '../../domain/entities/tt_time_report.dart';

typedef _Json = Map<String, dynamic>;

_Json _map(Object? raw) =>
    raw is Map ? Map<String, dynamic>.from(raw) : const {};

List<_Json> _list(Object? raw) => [
  if (raw is List)
    for (final item in raw)
      if (item is Map) _map(item),
];

String _text(Object? raw) => raw == null ? '' : '$raw'.trim();

double _num(Object? raw) => raw is num
    ? raw.toDouble()
    : double.tryParse(_text(raw).replaceAll(',', '.')) ?? 0;

String _day(Object? raw) {
  final text = _text(raw);
  return text.length > 10 ? text.substring(0, 10) : text;
}

TtInvoiceDocument? parseInvoiceDocument(Object? raw) {
  final doc = _map(raw);
  if (doc['v'] != 1) return null;
  final legal = _map(doc['legal']);
  final cover = _map(doc['cover']);
  final address = cover['recipientAddressLines'];
  return TtInvoiceDocument(
    manual: doc['manual'] == true,
    legal: {
      for (final MapEntry(:key, :value) in legal.entries)
        if ((value is String || value is num) && _text(value).isNotEmpty)
          key: _text(value),
    },
    services: [
      for (final line in _list(legal['serviceLines']))
        if (_text(line['description']).isNotEmpty ||
            _text(line['amountFormatted']).isNotEmpty)
          InvoiceServiceLine(
            _text(line['description']),
            _text(line['amountFormatted']),
          ),
    ],
    withoutDisclaimer: legal['paymentDisclaimerHidden'] == true,
    russian: switch (cover['coverLanguage']) {
      'RU' => true,
      'ENG' => false,
      _ => null,
    },
    company: _text(cover['recipientCompany']),
    address: [
      if (address is List)
        for (final line in address)
          if (_text(line).isNotEmpty) _text(line),
    ],
    period: _text(cover['servicesMonthYear']),
    combined: doc['reportLayout'] == 'combined'
        ? _report(_map(doc['combinedReport']))
        : null,
    cover: {
      for (final MapEntry(:key, :value) in cover.entries)
        if (value is String) key: value.trim(),
    },
    timeReport: _timeReport(_map(doc['timeReport'])),
    initiators: doc['showServiceInitiatorName'] == true,
    parts: _parts(doc['includedPageKeys'] ?? doc['included_page_keys']),
  );
}

Set<InvoicePart> _parts(Object? raw) => {
  if (raw is List)
    for (final key in raw)
      if (key == 'cover')
        InvoicePart.letter
      else if (key == 'invoice')
        InvoicePart.invoice
      else if (key is String && key.startsWith('tr:'))
        InvoicePart.report,
};

TimeReport? _timeReport(_Json m) {
  if (m['currency'] is! String ||
      m['detailSlots'] is! List ||
      m['summarySlots'] is! List) {
    return null;
  }
  List<TimeReportRow> rows(String key) => [
    for (final row in _list(m[key]))
      TimeReportRow(
        date: _text(row['date']),
        initials: _text(row['initials']),
        task: _text(row['task']),
        description: _text(row['description']),
        hours: _text(row['hours']),
        rate: _text(row['hourlyRate']),
        amount: _text(row['amount']),
      ),
  ].where((row) => !row.isEmpty).toList();
  final currency = _text(m['currency']).toUpperCase();
  return TimeReport(
    currency: currency.isEmpty ? 'USD' : currency,
    time: rows('detailSlots'),
    mehnat: rows('mehnatSlots'),
    fixedFees: rows('fixedFeeSlots'),
    expenses: rows('expenseSlots'),
    people: [
      for (final row in _list(m['summarySlots']))
        TimeReportPerson(
          initials: _text(row['initials']),
          name: _text(row['name']),
          title: _text(row['title']),
          hours: _text(row['hours']),
          rate: _text(row['hourlyRate']),
          amount: _text(row['totalPrice']),
        ),
    ].where((row) => !row.isEmpty).toList(),
    timeHours: _text(m['detailTotalHoursDisplay']),
    timeAmount: _text(m['detailTotalAmountDisplay']),
    mehnatHours: _text(m['mehnatTotalHoursDisplay']),
    mehnatAmount: _text(m['mehnatTotalAmountDisplay']),
    fixedFeesAmount: _text(m['fixedFeeTotalAmountDisplay']),
    expensesAmount: _text(m['expenseTotalAmountDisplay']),
    totalHours: _text(m['summaryGrandHoursDisplay']),
    totalAmount: _text(m['summaryGrandAmountDisplay']),
    title: _text(m['reportTitle']),
  );
}

CombinedReport? _report(_Json m) {
  if (m['feeTitle'] is! String ||
      m['currency'] is! String ||
      m['projects'] is! List ||
      m['people'] is! List ||
      m['shares'] is! List) {
    return null;
  }
  return CombinedReport(
    feeTitle: _text(m['feeTitle']),
    currency: _text(m['currency']).toUpperCase(),
    layout: m['layout'] == CombinedLayout.perProject.name
        ? CombinedLayout.perProject
        : CombinedLayout.merged,
    projects: [
      for (final p in _list(m['projects']))
        CombinedProject(
          name: _text(p['name']),
          pageTitle: _text(p['pageTitle']),
          lines: [for (final line in _list(p['lines'])) _line(line)],
          summary: [for (final row in _list(p['summary'])) _person(row)],
        ),
    ],
    people: [for (final row in _list(m['people'])) _person(row)],
    expenses: [
      for (final e in _list(m['expenses']))
        CombinedExpense(
          description: _text(e['description']),
          date: _day(e['date']),
          amount: _num(e['amount']),
          projectName: _text(e['projectName']),
        ),
    ],
    shares: [
      for (final s in _list(m['shares']))
        CombinedShare(
          name: _text(s['name']),
          percent: _num(s['percent']),
          expenses: _num(s['expenses']),
          total: _num(s['total']),
        ),
    ],
    totalHours: _num(m['totalHours']),
    totalFees: _num(m['totalFees']),
    totalExpenses: _num(m['totalExpenses']),
  );
}

CombinedLine _line(_Json m) => CombinedLine(
  date: _day(m['date']),
  user: _text(m['user']),
  initials: _text(m['initials']),
  task: _text(m['task']),
  description: _text(m['description']),
  hours: _num(m['hours']),
  rate: _num(m['rate']),
  amount: _num(m['amount']),
  flatFee: m['flatFee'] == true,
);

CombinedPerson _person(_Json m) => CombinedPerson(
  initials: _text(m['initials']),
  name: _text(m['name']),
  title: _text(m['title']),
  hours: _num(m['hours']),
  rate: _num(m['rate']),
  amount: _num(m['amount']),
  entries: m['entries'] == null ? null : _num(m['entries']).round(),
);

_Json combinedReportJson(CombinedReport report) => {
  'feeTitle': report.feeTitle,
  'currency': report.currency,
  'layout': report.layout.name,
  'projects': [
    for (final p in report.projects)
      {
        'name': p.name,
        if (p.pageTitle.isNotEmpty) 'pageTitle': p.pageTitle,
        'lines': [
          for (final line in p.lines)
            {
              'date': line.date,
              'user': line.user,
              'initials': line.initials,
              'task': line.task,
              'description': line.description,
              'hours': line.hours,
              'rate': line.rate,
              'amount': line.amount,
              if (line.flatFee) 'flatFee': true,
            },
        ],
        if (p.summary.isNotEmpty)
          'summary': [for (final row in p.summary) _personJson(row)],
      },
  ],
  'people': [for (final row in report.people) _personJson(row)],
  'expenses': [
    for (final e in report.expenses)
      {
        'description': e.description,
        'date': e.date,
        'amount': e.amount,
        'projectName': e.projectName,
      },
  ],
  'shares': [
    for (final s in report.shares)
      {
        'name': s.name,
        'percent': s.percent,
        'expenses': s.expenses,
        'total': s.total,
      },
  ],
  'totalHours': report.totalHours,
  'totalFees': report.totalFees,
  'totalExpenses': report.totalExpenses,
};

_Json _personJson(CombinedPerson row) => {
  'initials': row.initials,
  'name': row.name,
  'title': row.title,
  'hours': row.hours,
  'rate': row.rate,
  'amount': row.amount,
  'entries': ?row.entries,
};
