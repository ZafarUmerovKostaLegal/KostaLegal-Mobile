import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/tt_invoice_letter.dart';
import '../../domain/tt_invoice_print.dart';
import 'tt_report_tables.dart';

typedef InvoicePdfAssets = ({
  ByteData regular,
  ByteData bold,
  Uint8List logo,
  Uint8List? signature,
});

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
  InvoiceLetter? letter,
  List<ReportSection> sections = const [],
  InvoicePageText? page,
}) {
  final document = pw.Document(
    title: page?.number ?? sections.firstOrNull?.title ?? letter?.company,
    creator: 'Kosta Legal',
  );
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(assets.regular),
    bold: pw.Font.ttf(assets.bold),
  );
  final logo = pw.MemoryImage(assets.logo);
  if (letter != null) {
    document.addPage(_letterPage(letter, theme, logo, assets.signature));
  }
  for (final section in sections) {
    document.addPage(_sectionPages(section, theme, logo));
  }
  if (page != null) document.addPage(_invoicePage(page, theme, logo));
  return document.save();
}

pw.Page _letterPage(
  InvoiceLetter letter,
  pw.ThemeData theme,
  pw.ImageProvider logo,
  Uint8List? signature,
) {
  const mm = PdfPageFormat.mm;
  pw.Widget contacts(List<String> lines) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.end,
    children: [
      for (final line in lines)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 2),
          child: _text(line, size: 8, color: _muted),
        ),
    ],
  );
  return pw.MultiPage(
    maxPages: _maxPages,
    theme: theme,
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(30 * mm, 20 * mm, 12 * mm, 20 * mm),
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    build: (_) => [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Image(logo, height: 50, width: 50 * _logoAspect),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              contacts([...letter.address, firmPhone]),
              pw.SizedBox(height: 6),
              contacts(const [firmEmail, firmWeb]),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 34),
      _text(letter.date),
      pw.SizedBox(height: 16),
      _text(letter.company, bold: true),
      for (final line in letter.companyAddress) _text(line),
      pw.SizedBox(height: 16),
      _text(letter.attention, bold: true),
      _text(letter.attentionTitle),
      pw.SizedBox(height: 16),
      _text(letter.greeting),
      for (final paragraph in letter.paragraphs) ...[
        pw.SizedBox(height: 12),
        _text(paragraph),
      ],
      pw.SizedBox(height: 26),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _text(letter.closing),
          pw.SizedBox(height: 14),
          if (signature == null)
            pw.SizedBox(height: 40)
          else
            pw.Image(
              pw.MemoryImage(signature),
              width: 200,
              height: 54,
              alignment: pw.Alignment.centerLeft,
            ),
          pw.SizedBox(height: 6),
          pw.Container(width: 200, height: 0.5, color: _muted),
          pw.SizedBox(height: 8),
          _text(letter.signatory.name, bold: true),
          _text(letter.signatoryTitle),
        ],
      ),
    ],
  );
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

List<pw.Widget> _sheet(ReportTable sheet, {PdfColor accent = _head}) {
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
      pw.NewPage(freeSpace: 90),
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

pw.Page _sectionPages(
  ReportSection section,
  pw.ThemeData theme,
  pw.ImageProvider logo,
) {
  final merged = section.kind == ReportSectionKind.merged;
  final time = section.kind == ReportSectionKind.time;
  return pw.MultiPage(
    maxPages: _maxPages,
    theme: theme,
    pageFormat: PdfPageFormat.a4,
    margin: switch (section.kind) {
      ReportSectionKind.merged => const pw.EdgeInsets.fromLTRB(42, 36, 36, 40),
      ReportSectionKind.project => const pw.EdgeInsets.fromLTRB(20, 22, 20, 28),
      ReportSectionKind.time => const pw.EdgeInsets.fromLTRB(36, 30, 36, 28),
    },
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    header: merged
        ? null
        : (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              if (!time && context.pageNumber == 1) ...[
                _letterhead(logo, 36),
                pw.SizedBox(height: 10),
              ],
              pw.Container(
                color: _red,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 3,
                ),
                child: _text(
                  section.confidential,
                  size: 8,
                  bold: true,
                  color: PdfColors.white,
                ),
              ),
              pw.Divider(height: 14, thickness: 1.2, color: _red),
            ],
          ),
    footer: time
        ? (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Divider(height: 14, thickness: 0.55, color: _red),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _red),
                ),
                child: _text(
                  '${context.pageNumber}',
                  size: 8,
                  bold: true,
                  color: _red,
                ),
              ),
            ],
          )
        : null,
    build: (_) => [
      if (merged) ...[_letterhead(logo, 42), pw.SizedBox(height: 14)],
      _text(section.title, bold: true, color: _red),
      pw.SizedBox(height: merged ? 10 : 8),
      for (final table in section.tables)
        ..._sheet(table, accent: merged ? _head : _red),
    ],
  );
}
