import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/entities/tt_combined_invoice.dart';
import '../../domain/tt_combined_logic.dart';
import '../../domain/tt_invoice_print.dart';
import '../../domain/tt_report_period.dart';

typedef InvoicePdfAssets = ({ByteData regular, ByteData bold, Uint8List logo});

const _red = PdfColor(232 / 255, 51 / 255, 55 / 255);
const _ink = PdfColor(0.12, 0.14, 0.18);
const _muted = PdfColor(0.41, 0.44, 0.52);
const _head = PdfColor(0.1, 0.1, 0.1);
const _grid = PdfColor(0.58, 0.64, 0.72);
const _maxPages = 1000;
const _logoAspect = 880 / 439;
const _rowLines = 40;

final _control = RegExp(r'[\x00-\x09\x0B-\x1F\x7F]');

String _clean(String text) => text.replaceAll(_control, ' ');

List<String> _split(String text, double weight) {
  final width = math.max(4, weight.floor());
  final parts = <String>[];
  final lines = <String>[];
  var used = 0;
  void flush() {
    if (lines.isNotEmpty) parts.add(lines.join('\n'));
    lines.clear();
    used = 0;
  }

  for (final line in text.split('\n')) {
    var rest = line;
    while (rest.length > (_rowLines - used) * width) {
      final room = (_rowLines - used) * width;
      final space = rest.lastIndexOf(' ', room);
      final cut = space > 0 ? space : room;
      lines.add(rest.substring(0, cut));
      rest = rest.substring(cut).trimLeft();
      flush();
    }
    lines.add(rest);
    used += rest.length ~/ width + 1;
    if (used >= _rowLines) flush();
  }
  flush();
  return parts;
}

List<List<String>> _splitRow(List<String> row, List<double> weights) {
  final cells = [for (final (i, text) in row.indexed) _split(text, weights[i])];
  final count = cells.fold(1, (most, parts) => math.max(most, parts.length));
  return [
    for (var i = 0; i < count; i++)
      [for (final parts in cells) i < parts.length ? parts[i] : ''],
  ];
}

pw.Widget _text(
  String text, {
  double size = 9,
  bool bold = false,
  PdfColor color = _ink,
  pw.TextAlign? align,
  int? maxLines,
}) => pw.Text(
  _clean(text),
  textAlign: align,
  maxLines: maxLines,
  style: pw.TextStyle(
    fontSize: size,
    lineSpacing: size * 0.25,
    color: color,
    fontWeight: bold ? pw.FontWeight.bold : null,
  ),
);

Future<Uint8List> buildInvoicePdf(
  InvoicePdfAssets assets, {
  InvoicePageText? page,
  CombinedReport? report,
}) {
  final document = pw.Document(
    title: page?.number ?? report?.feeTitle,
    creator: 'Kosta Legal',
  );
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(assets.regular),
    bold: pw.Font.ttf(assets.bold),
  );
  final logo = pw.MemoryImage(assets.logo);
  if (page != null) document.addPage(_invoicePage(page, theme, logo));
  if (report != null) {
    if (report.layout == CombinedLayout.perProject &&
        report.projects.isNotEmpty) {
      for (final i in report.projects.indexed) {
        document.addPage(_projectPages(report, i.$1, theme, logo));
      }
    } else {
      document.addPage(_mergedPages(report, theme, logo));
    }
  }
  return document.save();
}

pw.Page _invoicePage(
  InvoicePageText page,
  pw.ThemeData theme,
  pw.ImageProvider logo,
) {
  const mm = PdfPageFormat.mm;
  final numbered = page.services.length > 1;
  pw.Widget cell(
    pw.Widget child, {
    pw.EdgeInsets padding = const pw.EdgeInsets.fromLTRB(6, 6, 6, 6),
  }) => pw.Padding(padding: padding, child: child);
  pw.Widget total(PrintRow row, {PdfColor color = _ink}) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 3),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: _text(row.label, bold: true, color: color)),
        pw.SizedBox(width: 12),
        _text(row.value, bold: true),
      ],
    ),
  );
  return pw.MultiPage(
    maxPages: _maxPages,
    theme: theme,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30 * mm, 20 * mm, 12 * mm, 20 * mm),
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    build: (_) => [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (page.firmName.isNotEmpty) _text(page.firmName, bold: true),
                for (final line in page.firmLines)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 2),
                    child: _text(line, color: _muted),
                  ),
              ],
            ),
          ),
          pw.SizedBox(width: 24),
          pw.Image(logo, height: 46, width: 46 * _logoAspect),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Container(
        color: _red,
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: _text(page.number, bold: true, color: PdfColors.white),
            ),
            pw.SizedBox(width: 12),
            _text(page.date, bold: true, color: PdfColors.white),
          ],
        ),
      ),
      pw.SizedBox(height: 14),
      pw.Row(
        children: [
          pw.Expanded(flex: 52, child: _text(page.billTo, bold: true)),
          pw.Expanded(flex: 48, child: _text(page.caseTitle, bold: true)),
        ],
      ),
      pw.Divider(height: 9, thickness: 1.1, color: _head),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 52,
            child: pw.Padding(
              padding: const pw.EdgeInsets.only(right: 12),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _text(page.company.isEmpty ? '—' : page.company, bold: true),
                  if (page.address.isNotEmpty) ...[
                    pw.SizedBox(height: 3),
                    _text('${page.addressLabel}:', bold: true, color: _muted),
                    for (final line in page.address) _text(line, color: _muted),
                  ],
                  for (final row in page.payerBank)
                    _text('${row.label}: ${row.value}', color: _muted),
                ],
              ),
            ),
          ),
          pw.Expanded(flex: 48, child: _text(page.caseLine)),
        ],
      ),
      pw.SizedBox(height: 14),
      pw.Table(
        columnWidths: {
          if (numbered) 0: const pw.FixedColumnWidth(26),
          numbered ? 1 : 0: const pw.FlexColumnWidth(72),
          numbered ? 2 : 1: const pw.FlexColumnWidth(28),
        },
        border: const pw.TableBorder(
          horizontalInside: pw.BorderSide(color: _red, width: 0.6),
          bottom: pw.BorderSide(color: _red, width: 0.6),
        ),
        children: [
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: _head),
            children: [
              if (numbered)
                cell(_text(page.itemHead, bold: true, color: PdfColors.white)),
              cell(
                _text(page.descriptionHead, bold: true, color: PdfColors.white),
              ),
              cell(
                _text(
                  page.totalHead,
                  bold: true,
                  color: PdfColors.white,
                  align: pw.TextAlign.right,
                ),
              ),
            ],
          ),
          for (final (i, line) in page.services.indexed)
            for (final [number, text, amount] in _splitRow(
              ['${i + 1}', line.description, line.amount],
              const [10, 50, 20],
            ))
              pw.TableRow(
                children: [
                  if (numbered) cell(_text(number)),
                  cell(_text(text)),
                  cell(_text(amount, bold: true, align: pw.TextAlign.right)),
                ],
              ),
        ],
      ),
      pw.SizedBox(height: 12),
      pw.Padding(
        padding: const pw.EdgeInsets.only(left: 200),
        child: pw.Column(
          children: [
            for (final row in page.totals) total(row),
            total(page.due, color: _red),
          ],
        ),
      ),
      pw.SizedBox(height: 34),
      pw.Center(
        child: _text(page.thanks, color: _muted, align: pw.TextAlign.center),
      ),
      if (page.disclaimer.isNotEmpty) ...[
        pw.SizedBox(height: 6),
        _text(page.disclaimer, color: _muted),
      ],
    ],
  );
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

class _Sheet {
  const _Sheet({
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

List<pw.Widget> _sheet(_Sheet sheet, {PdfColor accent = _head}) {
  pw.Widget cell(
    int column,
    String text, {
    bool bold = false,
    PdfColor color = _ink,
  }) {
    final right = sheet.right.contains(column);
    final child = _text(
      text,
      size: 7,
      bold: bold,
      color: color,
      align: right ? pw.TextAlign.right : null,
      maxLines: right ? 1 : null,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      child: right && text.isNotEmpty
          ? pw.Align(
              alignment: pw.Alignment.topRight,
              child: pw.FittedBox(fit: pw.BoxFit.scaleDown, child: child),
            )
          : child,
    );
  }

  return [
    if (sheet.title.isNotEmpty) ...[
      pw.SizedBox(height: 16),
      _text(sheet.title, size: 10.5, bold: true, color: accent),
      pw.SizedBox(height: 6),
    ],
    pw.Table(
      columnWidths: {
        for (final (i, weight) in sheet.weights.indexed)
          i: pw.FlexColumnWidth(weight),
      },
      border: const pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _grid, width: 0.4),
        bottom: pw.BorderSide(color: _grid, width: 0.4),
      ),
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: _red),
          verticalAlignment: pw.TableCellVerticalAlignment.middle,
          children: [
            for (final (i, head) in sheet.heads.indexed)
              cell(i, head, bold: true, color: PdfColors.white),
          ],
        ),
        for (final row in sheet.rows)
          for (final part in _splitRow(row, sheet.weights))
            pw.TableRow(
              children: [for (final (i, text) in part.indexed) cell(i, text)],
            ),
        if (sheet.total case final total?)
          pw.TableRow(
            children: [
              for (final (i, text) in total.indexed)
                cell(i, text, bold: true, color: accent),
            ],
          ),
      ],
    ),
  ];
}

double _sum(Iterable<double> values) => values.fold(0, (a, b) => a + b);

_Sheet _flatSheet(
  List<CombinedLine> lines,
  String currency,
  String Function(double) money,
) => _Sheet(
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

_Sheet _expenseSheet(
  List<CombinedExpense> expenses,
  String currency,
  String Function(double) money,
) => _Sheet(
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

pw.Widget _letterhead(pw.ImageProvider logo, double height) => pw.Row(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
  children: [
    pw.Image(logo, height: height, width: height * _logoAspect),
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        for (final line in letterheadLines) _text(line, size: 6, color: _muted),
      ],
    ),
  ],
);

pw.Page _mergedPages(
  CombinedReport report,
  pw.ThemeData theme,
  pw.ImageProvider logo,
) {
  final currency = _or(report.currency, 'USD');
  final lines = [for (final project in report.projects) ...project.lines];
  final hourly = hourlyLines(lines);
  final flat = flatFeeLines(lines);
  final flatHours = _sum(flat.map((line) => line.hours));
  final flatFees = _sum(flat.map((line) => line.amount));
  final hours = (report.totalHours - flatHours).toStringAsFixed(2);
  return pw.MultiPage(
    maxPages: _maxPages,
    theme: theme,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(42, 36, 36, 40),
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    build: (_) => [
      _letterhead(logo, 42),
      pw.SizedBox(height: 14),
      _text(report.feeTitle.toUpperCase(), bold: true, color: _red),
      pw.SizedBox(height: 10),
      ..._sheet(
        _Sheet(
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
      ),
      if (flat.isNotEmpty) ..._sheet(_flatSheet(flat, currency, _spaced)),
      ..._sheet(
        _Sheet(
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
      ),
      if (report.expenses.isNotEmpty)
        ..._sheet(_expenseSheet(report.expenses, currency, _spaced)),
      ..._sheet(
        _Sheet(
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
      ),
    ],
  );
}

pw.Page _projectPages(
  CombinedReport report,
  int index,
  pw.ThemeData theme,
  pw.ImageProvider logo,
) {
  final currency = _or(report.currency, 'USD');
  final project = report.projects[index];
  final hourly = hourlyLines(project.lines);
  final flat = flatFeeLines(project.lines);
  final people = projectPeople(report, project);
  final expenses = projectExpenses(report, index);
  final title = project.pageTitle.isEmpty
      ? '${report.feeTitle} (${project.name})'
      : project.pageTitle;
  return pw.MultiPage(
    maxPages: _maxPages,
    theme: theme,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(20, 22, 20, 28),
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    header: (context) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        if (context.pageNumber == 1) ...[
          _letterhead(logo, 36),
          pw.SizedBox(height: 10),
        ],
        pw.Container(
          color: _red,
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: _text(
            'PRIVATE AND CONFIDENTIAL',
            size: 8,
            bold: true,
            color: PdfColors.white,
          ),
        ),
        pw.Divider(height: 14, thickness: 1.2, color: _red),
      ],
    ),
    build: (_) => [
      _text(title.toUpperCase(), bold: true, color: _red),
      pw.SizedBox(height: 8),
      if (hourly.isNotEmpty)
        ..._sheet(
          accent: _red,
          _Sheet(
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
        ),
      if (flat.isNotEmpty)
        ..._sheet(accent: _red, _flatSheet(flat, currency, _comma)),
      ..._sheet(
        accent: _red,
        _Sheet(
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
      ),
      if (expenses.isNotEmpty)
        ..._sheet(accent: _red, _expenseSheet(expenses, currency, _comma)),
      if (index == report.projects.length - 1 && report.projects.length > 1)
        ..._sheet(accent: _red, _projectsSheet(report, currency)),
    ],
  );
}

_Sheet _projectsSheet(CombinedReport report, String currency) {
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
  return _Sheet(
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
