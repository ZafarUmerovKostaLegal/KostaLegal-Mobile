import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../../../core/export/docx.dart';
import '../../domain/tt_invoice_letter.dart';
import '../../domain/tt_invoice_print.dart';
import 'tt_report_tables.dart';

const _red = 'E83337';
const _head = '1A1A1A';
const _muted = '64748B';
const _white = 'FFFFFF';
const _line = 'CBD5E1';
const _width = 10336;
const _logoId = 2;
const _signatureId = 3;

String _cell(
  int width,
  String content, {
  String? fill,
  bool bordered = false,
}) =>
    '<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>'
    '${bordered ? '<w:tcBorders><w:bottom w:val="single" w:sz="4" w:space="0" w:color="$_line"/></w:tcBorders>' : ''}'
    '${fill == null ? '' : '<w:shd w:val="clear" w:color="auto" w:fill="$fill"/>'}'
    '</w:tcPr>$content</w:tc>';

String _row(List<String> cells, {bool head = false}) =>
    '<w:tr><w:trPr>${head ? '<w:tblHeader/>' : ''}</w:trPr>'
    '${cells.join()}</w:tr>';

String _table(List<int> widths, List<String> rows) =>
    '<w:tbl><w:tblPr><w:tblW w:w="$_width" w:type="dxa"/>'
    '<w:tblLayout w:type="fixed"/>'
    '<w:tblCellMar><w:top w:w="40" w:type="dxa"/>'
    '<w:left w:w="70" w:type="dxa"/><w:bottom w:w="40" w:type="dxa"/>'
    '<w:right w:w="70" w:type="dxa"/></w:tblCellMar></w:tblPr>'
    '<w:tblGrid>${[for (final w in widths) '<w:gridCol w:w="$w"/>'].join()}'
    '</w:tblGrid>${rows.join()}</w:tbl>';

String _text(
  String text, {
  int size = 20,
  bool bold = false,
  String? color,
  String align = 'left',
  int before = 0,
  int after = 0,
  bool keep = false,
}) => [
  for (final (i, line) in text.split('\n').indexed)
    docxParagraph(
      docxRun(line, size: size, bold: bold, color: color),
      align: align,
      before: i == 0 ? before : 0,
      after: after,
      keep: keep,
    ),
].join();

List<int> _widths(List<double> weights) {
  final sum = weights.fold<double>(0, (a, b) => a + b);
  return [for (final w in weights) (w / sum * _width).round()];
}

String _letterhead(List<String> lines) => _table(
  const [5368, 4968],
  [
    _row([
      _cell(
        5368,
        docxParagraph(docxPicture(_logoId, 'Kosta Legal', 160, 80), line: 240),
      ),
      _cell(
        4968,
        [
          for (final line in lines)
            _text(line, size: 16, color: _muted, align: 'right'),
        ].join(),
      ),
    ]),
  ],
);

String _reportTable(ReportTable table, String accent) {
  final widths = _widths(table.weights);
  String cells(
    List<String> texts, {
    bool bold = false,
    String? color,
    String? fill,
    bool head = false,
  }) => _row([
    for (final (i, text) in texts.indexed)
      _cell(
        widths[i],
        _text(
          text,
          size: 15,
          bold: bold,
          color: color,
          align: table.right.contains(i) ? 'right' : 'left',
        ),
        fill: fill,
        bordered: true,
      ),
  ], head: head);
  return [
    if (table.title.isNotEmpty)
      _text(
        table.title,
        size: 22,
        bold: true,
        color: accent,
        before: 280,
        after: 100,
        keep: true,
      ),
    _table(widths, [
      cells(table.heads, bold: true, color: _white, fill: _red, head: true),
      for (final row in table.rows) cells(row),
      if (table.total case final total?)
        cells(total, bold: true, color: accent),
    ]),
  ].join();
}

String _letter(InvoiceLetter letter, Uint8List? signature) {
  final picture = signature == null ? null : img.decodePng(signature);
  final height = picture == null
      ? 0
      : (200 * picture.height / picture.width).round();
  return [
    _letterhead([...letter.address, firmPhone, firmEmail, firmWeb]),
    _text(letter.date, before: 480, after: 240),
    _text(letter.company, bold: true),
    for (final line in letter.companyAddress) _text(line),
    _text(letter.attention, bold: true, before: 240),
    _text(letter.attentionTitle),
    _text(letter.greeting, before: 240, after: 160),
    for (final paragraph in letter.paragraphs) _text(paragraph, after: 160),
    _text(letter.closing, before: 240, after: 160, keep: true),
    if (picture != null)
      docxParagraph(
        docxPicture(
          _signatureId,
          letter.signatory.name,
          height > 90 ? (90 * picture.width / picture.height).round() : 200,
          height > 90 ? 90 : height,
        ),
        line: 240,
        keep: true,
      ),
    _text('_________________________', color: _muted, after: 60, keep: true),
    _text(letter.signatory.name, bold: true, keep: true),
    _text(letter.signatoryTitle),
  ].join();
}

String _section(ReportSection section) {
  final merged = section.kind == ReportSectionKind.merged;
  return [
    if (section.kind != ReportSectionKind.time) _letterhead(letterheadLines),
    if (section.confidential.isNotEmpty)
      _text(
        section.confidential,
        size: 18,
        bold: true,
        color: _red,
        align: 'right',
        after: 120,
      ),
    _text(
      section.title,
      size: 22,
      bold: true,
      color: _red,
      before: merged ? 200 : 0,
      after: 160,
    ),
    for (final table in section.tables)
      _reportTable(table, merged ? _head : _red),
  ].join();
}

String _invoice(InvoicePageText page) {
  final numbered = page.services.length > 1;
  final widths = numbered ? const [600, 6936, 2800] : const [7236, 3100];
  String total(PrintRow row, {String? color}) => _row([
    _cell(3000, _text('')),
    _cell(4836, _text(row.label, bold: true, color: color)),
    _cell(2500, _text(row.value, bold: true, align: 'right')),
  ]);
  return [
    _letterhead([
      if (page.firmName.isNotEmpty) page.firmName,
      ...page.firmLines,
    ]),
    _text('', after: 60),
    _table(
      const [6336, 4000],
      [
        _row([
          _cell(
            6336,
            _text(page.number, bold: true, color: _white),
            fill: _red,
          ),
          _cell(
            4000,
            _text(page.date, bold: true, color: _white, align: 'right'),
            fill: _red,
          ),
        ]),
      ],
    ),
    _text('', after: 60),
    _table(
      const [5368, 4968],
      [
        _row([
          _cell(5368, _text(page.billTo, bold: true), bordered: true),
          _cell(4968, _text(page.caseTitle, bold: true), bordered: true),
        ]),
        _row([
          _cell(
            5368,
            [
              _text(page.company.isEmpty ? '—' : page.company, bold: true),
              if (page.address.isNotEmpty)
                _text('${page.addressLabel}:', bold: true, color: _muted),
              for (final line in page.address) _text(line, color: _muted),
              for (final row in page.payerBank)
                _text('${row.label}: ${row.value}', color: _muted),
            ].join(),
          ),
          _cell(4968, _text(page.caseLine)),
        ]),
      ],
    ),
    _text('', after: 60),
    _table(widths, [
      _row([
        for (final (i, head) in [
          if (numbered) page.itemHead,
          page.descriptionHead,
          page.totalHead,
        ].indexed)
          _cell(
            widths[i],
            _text(
              head,
              bold: true,
              color: _white,
              align: i == widths.length - 1 ? 'right' : 'left',
            ),
            fill: _head,
          ),
      ], head: true),
      for (final (n, line) in page.services.indexed)
        _row([
          if (numbered) _cell(widths[0], _text('${n + 1}'), bordered: true),
          _cell(
            widths[widths.length - 2],
            _text(line.description),
            bordered: true,
          ),
          _cell(
            widths.last,
            _text(line.amount, bold: true, align: 'right'),
            bordered: true,
          ),
        ]),
    ]),
    _text('', after: 60),
    _table(
      const [3000, 4836, 2500],
      [for (final row in page.totals) total(row), total(page.due, color: _red)],
    ),
    _text(page.thanks, color: _muted, align: 'center', before: 480, after: 120),
    if (page.disclaimer.isNotEmpty) _text(page.disclaimer, color: _muted),
  ].join();
}

Uint8List buildInvoiceDocx({
  required Uint8List logo,
  Uint8List? signature,
  InvoiceLetter? letter,
  List<ReportSection> sections = const [],
  InvoicePageText? page,
}) => packDocx(
  [
    if (letter != null) _letter(letter, signature),
    for (final section in sections) _section(section),
    if (page != null) _invoice(page),
  ].join('<w:p><w:r><w:br w:type="page"/></w:r></w:p>'),
  images: {
    _logoId: ('logo', logo),
    if (letter != null && signature != null)
      _signatureId: ('signature', signature),
  },
);
