import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/entities/tt_invoice_document.dart';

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
