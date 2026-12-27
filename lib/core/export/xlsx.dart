import 'dart:typed_data';

import 'office_xml.dart';

const _spreadsheet =
    'application/vnd.openxmlformats-officedocument.spreadsheetml';
const _main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

enum XlsxAlign { left, center, right }

class XlsxStyle {
  const XlsxStyle({
    this.size = 9,
    this.bold = false,
    this.italic = false,
    this.color = '1E293B',
    this.fill,
    this.border,
    this.align = XlsxAlign.left,
    this.wrap = false,
    this.format,
  });

  final double size;
  final bool bold;
  final bool italic;
  final String color;
  final String? fill;
  final String? border;
  final XlsxAlign align;
  final bool wrap;
  final String? format;

  String get _font =>
      '<font>${bold ? '<b/>' : ''}${italic ? '<i/>' : ''}<sz val="$size"/>'
      '<color rgb="FF$color"/><name val="Calibri"/></font>';

  String get _fill => fill == null
      ? '<fill><patternFill patternType="none"/></fill>'
      : '<fill><patternFill patternType="solid"><fgColor rgb="FF$fill"/></patternFill></fill>';

  String get _border {
    if (border == null) return '<border/>';
    String side(String name) =>
        '<$name style="thin"><color rgb="FF$border"/></$name>';
    return '<border>${side('left')}${side('right')}${side('top')}'
        '${side('bottom')}</border>';
  }
}

class XlsxCell {
  const XlsxCell(this.value, this.style, {this.formula});

  final Object? value;
  final XlsxStyle style;
  final String? formula;
}

class XlsxRow {
  const XlsxRow(this.cells, {this.height});

  final List<XlsxCell> cells;
  final double? height;
}

class XlsxSheet {
  const XlsxSheet({
    required this.name,
    required this.widths,
    required this.rows,
    this.merges = const [],
    this.frozenRows = 0,
    this.filterRow,
    this.gridLines = true,
    this.landscape = false,
    this.tabColor,
    this.header,
    this.footer,
  });

  final String name;
  final List<double> widths;
  final List<XlsxRow> rows;
  final List<String> merges;
  final int frozenRows;
  final int? filterRow;
  final bool gridLines;
  final bool landscape;
  final String? tabColor;
  final String? header;
  final String? footer;
}

String xlsxColumn(int index) {
  var n = index + 1;
  var name = '';
  while (n > 0) {
    n -= 1;
    name = String.fromCharCode(65 + n % 26) + name;
    n ~/= 26;
  }
  return name;
}

class _Styles {
  final _fonts = <String>['<font><sz val="10"/><name val="Calibri"/></font>'];
  final _fills = <String>[
    '<fill><patternFill patternType="none"/></fill>',
    '<fill><patternFill patternType="gray125"/></fill>',
  ];
  final _borders = <String>['<border/>'];
  final _formats = <String>[];
  final _cells = <String>['<xf/>'];

  int _index(List<String> list, String xml) {
    final found = list.indexOf(xml);
    if (found >= 0) return found;
    list.add(xml);
    return list.length - 1;
  }

  int of(XlsxStyle style) {
    final format = style.format;
    return _index(
      _cells,
      '<xf numFmtId="${format == null ? 0 : 164 + _index(_formats, format)}" '
      'fontId="${_index(_fonts, style._font)}" '
      'fillId="${_index(_fills, style._fill)}" '
      'borderId="${_index(_borders, style._border)}" '
      'applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1" '
      'applyAlignment="1"><alignment horizontal="${style.align.name}" '
      'vertical="center"${style.wrap ? ' wrapText="1"' : ''}/></xf>',
    );
  }

  String get xml {
    String list(String tag, List<String> items) =>
        '<$tag count="${items.length}">${items.join()}</$tag>';
    return '<styleSheet xmlns="$_main">'
        '${_formats.isEmpty ? '' : list('numFmts', [for (final (i, f) in _formats.indexed) '<numFmt numFmtId="${164 + i}" formatCode="${xmlText(f)}"/>'])}'
        '${list('fonts', _fonts)}${list('fills', _fills)}'
        '${list('borders', _borders)}'
        '<cellStyleXfs count="1"><xf/></cellStyleXfs>'
        '${list('cellXfs', _cells)}'
        '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
        '</styleSheet>';
  }
}

String _cellXml(String ref, XlsxCell cell, int style) {
  final formula = cell.formula;
  final value = cell.value;
  if (value is num) {
    final f = formula == null ? '' : '<f>${xmlText(formula)}</f>';
    return '<c r="$ref" s="$style">$f<v>$value</v></c>';
  }
  final text = value?.toString() ?? '';
  if (text.isEmpty) return '<c r="$ref" s="$style"/>';
  final clipped = text.length > 32000 ? text.substring(0, 32000) : text;
  return '<c r="$ref" s="$style" t="inlineStr">'
      '<is><t xml:space="preserve">${xmlText(clipped)}</t></is></c>';
}

String _sheetXml(XlsxSheet sheet, _Styles styles) {
  final out = StringBuffer('<worksheet xmlns="$_main"><sheetPr>');
  if (sheet.tabColor case final color?) {
    out.write('<tabColor rgb="FF$color"/>');
  }
  if (sheet.landscape) out.write('<pageSetUpPr fitToPage="1"/>');
  out.write(
    '</sheetPr><sheetViews><sheetView workbookViewId="0"'
    '${sheet.gridLines ? '' : ' showGridLines="0"'}>',
  );
  if (sheet.frozenRows > 0) {
    out.write(
      '<pane ySplit="${sheet.frozenRows}" '
      'topLeftCell="A${sheet.frozenRows + 1}" '
      'activePane="bottomLeft" state="frozen"/>',
    );
  }
  out.write('</sheetView></sheetViews><cols>');
  for (final (i, width) in sheet.widths.indexed) {
    out.write(
      '<col min="${i + 1}" max="${i + 1}" width="$width" customWidth="1"/>',
    );
  }
  out.write('</cols><sheetData>');
  for (final (i, row) in sheet.rows.indexed) {
    final height = row.height;
    out.write(
      '<row r="${i + 1}"'
      '${height == null ? '' : ' ht="$height" customHeight="1"'}>',
    );
    for (final (c, cell) in row.cells.indexed) {
      out.write(
        _cellXml('${xlsxColumn(c)}${i + 1}', cell, styles.of(cell.style)),
      );
    }
    out.write('</row>');
  }
  out.write('</sheetData>');
  if (sheet.filterRow case final row?) {
    final last = xlsxColumn(sheet.widths.length - 1);
    out.write('<autoFilter ref="A$row:$last$row"/>');
  }
  if (sheet.merges.isNotEmpty) {
    out
      ..write('<mergeCells count="${sheet.merges.length}">')
      ..writeAll(sheet.merges.map((ref) => '<mergeCell ref="$ref"/>'))
      ..write('</mergeCells>');
  }
  if (sheet.landscape) {
    out.write(
      '<pageMargins left="0.4" right="0.4" top="0.6" bottom="0.6" '
      'header="0.2" footer="0.2"/>'
      '<pageSetup paperSize="9" orientation="landscape" fitToWidth="1" '
      'fitToHeight="0"/>',
    );
  }
  if (sheet.header != null || sheet.footer != null) {
    out.write('<headerFooter>');
    if (sheet.header case final text?) {
      out.write('<oddHeader>${xmlText(text)}</oddHeader>');
    }
    if (sheet.footer case final text?) {
      out.write('<oddFooter>${xmlText(text)}</oddFooter>');
    }
    out.write('</headerFooter>');
  }
  out.write('</worksheet>');
  return '$out';
}

Uint8List buildXlsx(List<XlsxSheet> sheets) {
  final styles = _Styles();
  final parts = {
    for (final (i, sheet) in sheets.indexed)
      'xl/worksheets/sheet${i + 1}.xml': _sheetXml(sheet, styles),
  };
  return packOffice({
    '[Content_Types].xml': contentTypes({
      '/xl/workbook.xml': '$_spreadsheet.sheet.main+xml',
      for (final name in parts.keys) '/$name': '$_spreadsheet.worksheet+xml',
      '/xl/styles.xml': '$_spreadsheet.styles+xml',
    }),
    '_rels/.rels': relationships({
      'rId1': ('officeDocument', 'xl/workbook.xml'),
    }),
    'xl/workbook.xml':
        '<workbook xmlns="$_main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets>${[for (final (i, sheet) in sheets.indexed) '<sheet name="${xmlText(sheet.name)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}</sheets>'
        '</workbook>',
    'xl/_rels/workbook.xml.rels': relationships({
      for (var i = 1; i <= sheets.length; i++)
        'rId$i': ('worksheet', 'worksheets/sheet$i.xml'),
      'rId${sheets.length + 1}': ('styles', 'styles.xml'),
    }),
    'xl/styles.xml': styles.xml,
    ...parts,
  });
}
