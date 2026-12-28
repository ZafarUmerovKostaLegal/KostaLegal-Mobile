import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/entities/tt_time_report.dart';
import '../../domain/tt_combined_logic.dart';
import '../../domain/tt_invoice_print.dart';
import '../../domain/tt_report_period.dart';
import '../../domain/tt_time_report_logic.dart';

class ReportTable {
  const ReportTable({
    this.title = '',
    required this.heads,
    required this.weights,
    required this.right,
    required this.rows,
    this.total,
  });

  final String title;
  final List<String> heads;
  final List<double> weights;
  final Set<int> right;
  final List<List<String>> rows;
  final List<String>? total;
}

enum ReportSectionKind { merged, project, time }

class ReportSection {
  const ReportSection({
    required this.kind,
    required this.title,
    required this.tables,
    this.confidential = '',
  });

  final ReportSectionKind kind;
  final String title;
  final String confidential;
  final List<ReportTable> tables;
}

String _spaced(double n) {
  final [whole, cents] = n.toStringAsFixed(2).split('.');
  return '${groupThousands(whole, ' ')}.$cents';
}

String _comma(double n) => _spaced(n).replaceAll('.', ',');

String _day(String iso) {
  final date = ttParseIsoDate(iso);
  if (date == null) return iso;
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(date.day)}.${two(date.month)}.${date.year}';
}

String _or(String text, [String other = '—']) => text.isEmpty ? other : text;

double _sum(Iterable<double> values) => values.fold(0, (a, b) => a + b);

ReportTable _flatSheet(
  List<CombinedLine> lines,
  String currency,
  String Function(double) money,
) => ReportTable(
  title: flatFeeTitle(lines),
  heads: [
    'Date',
    'Initials',
    'Task',
    'Description',
    'Per entry',
    'Rate',
    'Amount ($currency)',
  ],
  weights: const [11, 8, 13, 30, 8, 14, 16],
  right: const {4, 5, 6},
  rows: [
    for (final line in lines)
      [
        _day(line.date),
        _or(line.initials, line.user),
        _or(line.task),
        _or(line.description),
        money(1),
        money(lineRate(line)),
        money(line.amount),
      ],
  ],
  total: [
    '',
    '',
    '',
    'Total ($currency)',
    money(lines.length.toDouble()),
    '',
    money(_sum(lines.map((line) => line.amount))),
  ],
);

ReportTable _expenseSheet(
  List<CombinedExpense> expenses,
  String currency,
  String Function(double) money,
) => ReportTable(
  title: 'Reimbursable Expenses',
  heads: ['Description', 'Email date', 'Amount ($currency)'],
  weights: const [52, 18, 30],
  right: const {2},
  rows: [
    for (final e in expenses)
      [_or(e.description), _day(e.date), money(e.amount)],
  ],
  total: [
    'Subtotal ($currency)',
    '',
    money(_sum(expenses.map((e) => e.amount))),
  ],
);

String _entries(CombinedPerson person, String Function(double) hours) =>
    person.entries == null ? hours(person.hours) : '${person.entries} × entry';

List<ReportSection> combinedSections(CombinedReport report) =>
    report.layout == CombinedLayout.perProject && report.projects.isNotEmpty
    ? [
        for (var i = 0; i < report.projects.length; i++)
          _projectSection(report, i),
      ]
    : [_mergedSection(report)];

ReportSection _mergedSection(CombinedReport report) {
  final currency = _or(report.currency, 'USD');
  final lines = [for (final project in report.projects) ...project.lines];
  final hourly = hourlyLines(lines);
  final flat = flatFeeLines(lines);
  final flatHours = _sum(flat.map((line) => line.hours));
  final flatFees = _sum(flat.map((line) => line.amount));
  final hours = (report.totalHours - flatHours).toStringAsFixed(2);
  return ReportSection(
    kind: ReportSectionKind.merged,
    title: report.feeTitle.toUpperCase(),
    tables: [
      ReportTable(
        heads: [
          'Date',
          'Initials',
          'Task',
          'Description',
          'Hours',
          'Amount ($currency)',
        ],
        weights: const [14, 10, 16, 36, 8, 16],
        right: const {4, 5},
        rows: [
          for (final line in hourly)
            [
              _day(line.date),
              _or(line.initials, line.user),
              _or(line.task),
              _or(line.description),
              line.hours.toStringAsFixed(2),
              _spaced(line.amount),
            ],
        ],
        total: [
          'Total',
          '',
          '',
          '',
          hours,
          _spaced(report.totalFees - flatFees),
        ],
      ),
      if (flat.isNotEmpty) _flatSheet(flat, currency, _spaced),
      ReportTable(
        title: 'Summary of Services',
        heads: [
          'Initials',
          'Name',
          'Title',
          'Hours',
          'Rate ($currency)',
          'Amount ($currency)',
        ],
        weights: const [10, 22, 20, 11, 17, 20],
        right: const {3, 4, 5},
        rows: [
          for (final person in reportPeople(report))
            [
              person.initials,
              person.name,
              _or(person.title),
              _entries(person, (n) => n.toStringAsFixed(2)),
              _spaced(person.rate),
              _spaced(person.amount),
            ],
        ],
        total: ['Total', '', '', hours, '', _spaced(report.totalFees)],
      ),
      if (report.expenses.isNotEmpty)
        _expenseSheet(report.expenses, currency, _spaced),
      ReportTable(
        title: 'Shared amounts',
        heads: [
          'Project',
          '%',
          'Reimbursable expenses',
          'TO BE INVOICED ($currency)',
        ],
        weights: const [36, 14, 25, 25],
        right: const {1, 2, 3},
        rows: [
          for (final share in report.shares)
            [
              share.name,
              '${share.percent.toStringAsFixed(2)}%',
              share.expenses.abs() < 0.005 ? '-' : _spaced(share.expenses),
              _spaced(share.total),
            ],
        ],
        total: ['Total', '100%', '', _spaced(report.total)],
      ),
    ],
  );
}

ReportSection _projectSection(CombinedReport report, int index) {
  final currency = _or(report.currency, 'USD');
  final project = report.projects[index];
  final hourly = hourlyLines(project.lines);
  final flat = flatFeeLines(project.lines);
  final people = projectPeople(report, project);
  final expenses = projectExpenses(report, index);
  final title = project.pageTitle.isEmpty
      ? '${report.feeTitle} (${project.name})'
      : project.pageTitle;
  return ReportSection(
    kind: ReportSectionKind.project,
    title: title.toUpperCase(),
    confidential: 'PRIVATE AND CONFIDENTIAL',
    tables: [
      if (hourly.isNotEmpty)
        ReportTable(
          heads: [
            'Date',
            'Initials',
            'Task',
            'Description',
            'Hours',
            'Rate',
            'Amount ($currency)',
          ],
          weights: const [11, 8, 13, 30, 8, 14, 16],
          right: const {4, 5, 6},
          rows: [
            for (final line in hourly)
              [
                _day(line.date),
                _or(line.initials, line.user),
                _or(line.task),
                _or(line.description),
                _comma(line.hours),
                _comma(lineRate(line)),
                _comma(line.amount),
              ],
          ],
          total: [
            '',
            '',
            '',
            'Total ($currency)',
            _comma(_sum(hourly.map((line) => line.hours))),
            '',
            _comma(_sum(hourly.map((line) => line.amount))),
          ],
        ),
      if (flat.isNotEmpty) _flatSheet(flat, currency, _comma),
      ReportTable(
        title: 'Summary of Services',
        heads: [
          'Initials',
          'Name',
          'Title',
          'Hours',
          'Rate ($currency)',
          'Amount ($currency)',
        ],
        weights: const [9, 24, 21, 11, 16, 19],
        right: const {3, 4, 5},
        rows: [
          for (final person in people)
            [
              person.initials,
              person.name,
              _or(person.title),
              _entries(person, _comma),
              _comma(person.rate),
              _comma(person.amount),
            ],
        ],
        total: [
          '',
          '',
          'Total ($currency)',
          _comma(
            _sum(people.where((p) => p.entries == null).map((p) => p.hours)),
          ),
          '',
          _comma(_sum(people.map((p) => p.amount))),
        ],
      ),
      if (expenses.isNotEmpty) _expenseSheet(expenses, currency, _comma),
      if (index == report.projects.length - 1 && report.projects.length > 1)
        _projectsSheet(report, currency),
    ],
  );
}

ReportTable _projectsSheet(CombinedReport report, String currency) {
  final rows = [
    for (final (i, project) in report.projects.indexed)
      (
        name: project.name,
        hours: _sum(hourlyLines(project.lines).map((line) => line.hours)),
        fees: _sum(project.lines.map((line) => line.amount)),
        expenses: _sum(projectExpenses(report, i).map((e) => e.amount)),
      ),
  ];
  List<String> cells(String name, double hours, double fees, double expenses) =>
      [
        name,
        _comma(hours),
        _comma(fees),
        expenses == 0 ? '-' : _comma(expenses),
        _comma(fees + expenses),
      ];
  return ReportTable(
    title: 'Summary by Project',
    heads: [
      'Project',
      'Hours',
      'Fees ($currency)',
      'Expenses ($currency)',
      'Total ($currency)',
    ],
    weights: const [38, 11, 17, 17, 17],
    right: const {1, 2, 3, 4},
    rows: [
      for (final row in rows)
        cells(_or(row.name), row.hours, row.fees, row.expenses),
    ],
    total: cells(
      'Total ($currency)',
      _sum(rows.map((row) => row.hours)),
      _sum(rows.map((row) => row.fees)),
      _sum(rows.map((row) => row.expenses)),
    ),
  );
}

ReportSection timeReportSection(
  TimeReport report, {
  required String title,
  required bool russian,
  bool initiators = false,
}) {
  String text(String en, String ru) => russian ? ru : en;
  final code = report.currency;
  final amount = text('Amount ($code)', 'Сумма ($code)');
  final total = text('Total', 'Итого');
  final date = text('Date', 'Дата');
  final description = text('Description', 'Описание');
  final initials = text('Initials', 'Инициалы');
  final hours = text('Hours', 'Часы');

  ReportTable work(
    List<TimeReportRow> rows, {
    required String hoursHead,
    required String hoursTotal,
    required String amountTotal,
    String title = '',
  }) => ReportTable(
    title: title,
    heads: [
      date,
      initials,
      text('Task', 'Задача'),
      description,
      if (initiators) text('Name', 'Имя'),
      hoursHead,
      text('Rate', 'Ставка'),
      amount,
    ],
    weights: initiators
        ? const [11, 11, 14, 21, 10, 8, 12, 13]
        : const [11, 10, 14, 32, 9, 12, 13],
    right: initiators ? const {5, 6, 7} : const {4, 5, 6},
    rows: [
      for (final row in rows)
        () {
          final split = splitInitiator(row.description);
          return [
            row.date,
            row.initials,
            localizeReportTask(row.task, russian: russian),
            if (initiators) ...[split.note, split.name] else row.description,
            row.hours,
            row.rate,
            row.amount,
          ];
        }(),
    ],
    total: [total, '', '', '', if (initiators) '', hoursTotal, '', amountTotal],
  );

  return ReportSection(
    kind: ReportSectionKind.time,
    title: title,
    confidential: text('CONFIDENTIAL', 'КОНФИДЕНЦИАЛЬНО'),
    tables: [
      if (report.time.isNotEmpty)
        work(
          report.time,
          hoursHead: hours,
          hoursTotal: report.timeHours,
          amountTotal: report.timeAmount,
        ),
      if (report.mehnat.isNotEmpty)
        work(
          report.mehnat,
          title: 'My Mehnat',
          hoursHead: text('Per recording', 'За запись'),
          hoursTotal: report.mehnatHours,
          amountTotal: report.mehnatAmount,
        ),
      if (report.fixedFees.isNotEmpty)
        ReportTable(
          title: text('Fixed fee', 'Фиксированная сумма'),
          heads: [
            text('Scope description', 'Описание объёма'),
            text('fixed fee', 'Фиксированная сумма'),
            text('Amount', 'Сумма'),
          ],
          weights: const [46, 24, 30],
          right: const {2},
          rows: [
            for (final row in report.fixedFees)
              [
                fixedFeeScope(row),
                text('fixed fee', 'Фиксированная сумма'),
                row.amount,
              ],
          ],
          total: [total, '', report.fixedFeesAmount],
        ),
      if (report.people.isNotEmpty)
        ReportTable(
          title: text('Summary of services', 'Сводка по услугам'),
          heads: [
            initials,
            text('Name', 'ФИО'),
            text('Title', 'Должность'),
            hours,
            text('Hourly rate', 'Ставка'),
            text('Total price ($code)', 'Итого ($code)'),
          ],
          weights: const [10, 24, 20, 10, 16, 20],
          right: const {3, 4, 5},
          rows: [
            for (final person in report.people)
              [
                person.initials,
                person.name,
                person.title,
                person.hours,
                person.rate,
                person.amount,
              ],
          ],
          total: [total, '', '', report.totalHours, '', report.totalAmount],
        ),
      if (report.expenses.isNotEmpty)
        ReportTable(
          title: text('Expenses', 'Расходы'),
          heads: [date, description, amount],
          weights: const [16, 60, 24],
          right: const {2},
          rows: [
            for (final row in report.expenses)
              [row.date, row.description, row.amount],
          ],
          total: [total, '', report.expensesAmount],
        ),
    ],
  );
}
