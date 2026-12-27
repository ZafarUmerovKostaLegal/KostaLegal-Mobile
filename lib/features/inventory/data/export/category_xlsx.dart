import 'dart:typed_data';

import '../../domain/inventory_card.dart';
import '../../domain/inventory_logic.dart';
import '../../../../core/export/office_xml.dart';

const _spreadsheet =
    'application/vnd.openxmlformats-officedocument.spreadsheetml';
const _main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

const _styles =
    '<styleSheet xmlns="$_main">'
    '<fonts count="5">'
    '<font><sz val="10"/><name val="Calibri"/></font>'
    '<font><b/><sz val="13"/><color rgb="FF1E293B"/><name val="Calibri"/></font>'
    '<font><b/><sz val="9"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
    '<font><sz val="9"/><name val="Calibri"/></font>'
    '<font><i/><sz val="8"/><color rgb="FF64748B"/><name val="Calibri"/></font>'
    '</fonts>'
    '<fills count="5">'
    '<fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FF1E293B"/></patternFill></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFFFFFFF"/></patternFill></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFF8FAFC"/></patternFill></fill>'
    '</fills>'
    '<borders count="2"><border/>'
    '<border>'
    '<left style="thin"><color rgb="FFE2E8F0"/></left>'
    '<right style="thin"><color rgb="FFE2E8F0"/></right>'
    '<top style="thin"><color rgb="FFE2E8F0"/></top>'
    '<bottom style="thin"><color rgb="FFE2E8F0"/></bottom>'
    '</border></borders>'
    '<cellStyleXfs count="1"><xf/></cellStyleXfs>'
    '<cellXfs count="6">'
    '<xf/>'
    '<xf fontId="1" applyFont="1" applyAlignment="1"><alignment vertical="center"/></xf>'
    '<xf fontId="2" fillId="2" borderId="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>'
    '<xf fontId="3" fillId="3" borderId="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>'
    '<xf fontId="3" fillId="4" borderId="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>'
    '<xf fontId="4" applyFont="1"/>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '</styleSheet>';

String _column(int index) => String.fromCharCode(65 + index);

String _cell(int column, int row, int style, String text) => text.isEmpty
    ? '<c r="${_column(column)}$row" s="$style"/>'
    : '<c r="${_column(column)}$row" s="$style" t="inlineStr">'
          '<is><t xml:space="preserve">${xmlText(text)}</t></is></c>';

String _sheetName(String category) {
  final clean = category
      .replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ')
      .replaceAll(RegExp(r"^'+|'+$"), '')
      .trim();
  if (clean.isEmpty) return 'Техника';
  return clean.length > 31 ? clean.substring(0, 31).trim() : clean;
}

Uint8List buildCategoryXlsx(
  String category,
  List<List<String>> rows,
  DateTime now,
) {
  final last = _column(inventorySheetColumns.length - 1);
  final sheet = StringBuffer(
    '<worksheet xmlns="$_main">'
    '<sheetViews><sheetView workbookViewId="0">'
    '<pane ySplit="2" topLeftCell="A3" activePane="bottomLeft" state="frozen"/>'
    '</sheetView></sheetViews><cols>',
  );
  for (final (i, (_, width)) in inventorySheetColumns.indexed) {
    sheet.write(
      '<col min="${i + 1}" max="${i + 1}" width="$width" customWidth="1"/>',
    );
  }
  sheet
    ..write('</cols><sheetData>')
    ..write('<row r="1" ht="22" customHeight="1">')
    ..write(_cell(0, 1, 1, 'Инвентаризация — $category (${rows.length})'))
    ..write('</row><row r="2" ht="20" customHeight="1">');
  for (final (i, (title, _)) in inventorySheetColumns.indexed) {
    sheet.write(_cell(i, 2, 2, title));
  }
  sheet.write('</row>');
  for (final (index, row) in rows.indexed) {
    final r = index + 3;
    sheet.write('<row r="$r">');
    for (final (i, value) in row.indexed) {
      sheet.write(_cell(i, r, index.isEven ? 3 : 4, value));
    }
    sheet.write('</row>');
  }
  final footer = rows.length + 3;
  sheet
    ..write('<row r="$footer">')
    ..write(_cell(0, footer, 5, 'Сформировано: ${inventoryTimestamp(now)}'))
    ..write('</row></sheetData>')
    ..write('<mergeCells count="1"><mergeCell ref="A1:${last}1"/></mergeCells>')
    ..write('</worksheet>');

  return packOffice({
    '[Content_Types].xml': contentTypes({
      '/xl/workbook.xml': '$_spreadsheet.sheet.main+xml',
      '/xl/worksheets/sheet1.xml': '$_spreadsheet.worksheet+xml',
      '/xl/styles.xml': '$_spreadsheet.styles+xml',
    }),
    '_rels/.rels': relationships({
      'rId1': ('officeDocument', 'xl/workbook.xml'),
    }),
    'xl/workbook.xml':
        '<workbook xmlns="$_main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="${xmlText(_sheetName(category))}" sheetId="1" r:id="rId1"/></sheets>'
        '</workbook>',
    'xl/_rels/workbook.xml.rels': relationships({
      'rId1': ('worksheet', 'worksheets/sheet1.xml'),
      'rId2': ('styles', 'styles.xml'),
    }),
    'xl/styles.xml': _styles,
    'xl/worksheets/sheet1.xml': '$sheet',
  });
}
