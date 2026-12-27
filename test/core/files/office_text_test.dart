import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/files/office_text.dart';

Uint8List _zip(Map<String, String> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, utf8.encode(value)));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  test('a Word document becomes paragraphs and table rows', () {
    final parts = readOfficeText(
      _zip({
        'word/document.xml':
            '<w:document><w:p><w:r><w:t>Договор</w:t></w:r><w:r>'
            '<w:t xml:space="preserve"> №1 &amp; акт</w:t></w:r></w:p>'
            '<w:p/><w:p><w:r><w:t>А</w:t><w:tab/><w:t>Б</w:t></w:r></w:p>'
            '<w:tbl><w:tr><w:tc><w:p><w:r><w:t>Срок</w:t></w:r></w:p></w:tc>'
            '<w:tc><w:p><w:r><w:t>5 дней</w:t></w:r></w:p></w:tc></w:tr>'
            '</w:tbl></w:document>',
      }),
    );
    expect(parts!.single.rows, [
      ['Договор №1 & акт'],
      ['А\tБ'],
      ['Срок', '5 дней'],
    ]);
  });

  test('a workbook keeps sheets, cells and dates', () {
    final parts = readOfficeText(
      _zip({
        'xl/workbook.xml':
            '<workbook><sheets><sheet name="Счета" sheetId="1" r:id="r1"/>'
            '<sheet name="Скрытый" state="hidden" r:id="r2"/></sheets></workbook>',
        'xl/_rels/workbook.xml.rels':
            '<Relationships><Relationship Id="r1" Target="worksheets/a.xml"/>'
            '<Relationship Id="r2" Target="worksheets/a.xml"/></Relationships>',
        'xl/sharedStrings.xml':
            '<sst><si><t>Клиент</t></si><si><r><t>Аль</t></r><r><t>фа</t></r>'
            '</si></sst>',
        'xl/styles.xml':
            '<styleSheet><cellXfs><xf numFmtId="0"/><xf numFmtId="14"/>'
            '</cellXfs></styleSheet>',
        'xl/worksheets/a.xml':
            '<worksheet><sheetData>'
            '<row r="1"><c r="A1" t="s"><v>0</v></c>'
            '<c r="C1" t="s"><v>1</v></c></row>'
            '<row r="2"><c r="A2" s="1"><v>46023</v></c><c r="B2"/>'
            '<c r="C2"><v>0.30000000000000004</v></c>'
            '<c r="D2" t="b"><v>1</v></c></row>'
            '<row r="3"/></sheetData></worksheet>',
      }),
    );
    expect(parts!.map((part) => part.title), ['Счета']);
    expect(parts.single.rows, [
      ['Клиент', '', 'Альфа'],
      ['01.01.2026', '', '0.3', 'Да'],
    ]);
  });

  test('slides are read one by one', () {
    final parts = readOfficeText(
      _zip({
        'ppt/slides/slide1.xml': '<a:p><a:r><a:t>Первый</a:t></a:r></a:p>',
        'ppt/slides/slide2.xml': '<a:p><a:r><a:t>Второй</a:t></a:r></a:p>',
      }),
    );
    expect(parts!.map((part) => part.title), ['Слайд 1', 'Слайд 2']);
    expect(parts.last.rows, [
      ['Второй'],
    ]);
  });

  test('broken files give nothing', () {
    expect(readOfficeText(Uint8List.fromList([1, 2, 3])), isNull);
    expect(readOfficeText(_zip({'a.txt': 'x'})), isNull);
  });

  test('text is decoded from common encodings', () {
    expect(decodeFileText(Uint8List.fromList(utf8.encode('Ёж'))), 'Ёж');
    expect(decodeFileText(Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x41])), 'A');
    expect(
      decodeFileText(Uint8List.fromList([0xCF, 0xF0, 0xE8, 0xA8, 0xB9])),
      'ПриЁ№',
    );
    expect(decodeFileText(Uint8List.fromList([0xFF, 0xFE, 0x1F, 0x04])), 'П');
  });
}
