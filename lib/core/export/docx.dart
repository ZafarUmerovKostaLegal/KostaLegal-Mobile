import 'dart:typed_data';

import 'office_xml.dart';

const docxFont = 'Calibri Light';

const _emuPerPixel = 9525;
const _drawing = 'http://schemas.openxmlformats.org/drawingml/2006';
const _word = 'application/vnd.openxmlformats-officedocument.wordprocessingml';
const _main = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

String docxRun(
  String text, {
  int size = 22,
  bool bold = false,
  bool italic = false,
  String? color,
}) =>
    '<w:r><w:rPr>'
    '<w:rFonts w:ascii="$docxFont" w:hAnsi="$docxFont" w:cs="$docxFont"/>'
    '${bold ? '<w:b/>' : ''}${italic ? '<w:i/>' : ''}'
    '${color == null ? '' : '<w:color w:val="$color"/>'}'
    '<w:sz w:val="$size"/><w:szCs w:val="$size"/>'
    '</w:rPr><w:t xml:space="preserve">${xmlText(text)}</w:t></w:r>';

String docxParagraph(
  String content, {
  int before = 0,
  int after = 0,
  int line = 252,
  String align = 'left',
  bool keep = false,
}) =>
    '<w:p><w:pPr>${keep ? '<w:keepNext/>' : ''}'
    '<w:spacing w:before="$before" w:after="$after" '
    'w:line="$line" w:lineRule="auto"/><w:jc w:val="$align"/></w:pPr>'
    '$content</w:p>';

String docxPicture(int id, String name, int width, int height) {
  final size = 'cx="${width * _emuPerPixel}" cy="${height * _emuPerPixel}"';
  return '<w:r><w:drawing>'
      '<wp:inline distT="0" distB="0" distL="0" distR="0">'
      '<wp:extent $size/><wp:docPr id="$id" name="$name" descr="$name"/>'
      '<a:graphic xmlns:a="$_drawing/main"><a:graphicData uri="$_drawing/picture">'
      '<pic:pic xmlns:pic="$_drawing/picture">'
      '<pic:nvPicPr><pic:cNvPr id="$id" name="$name"/><pic:cNvPicPr/></pic:nvPicPr>'
      '<pic:blipFill><a:blip r:embed="rId$id"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
      '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext $size/></a:xfrm>'
      '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
      '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>';
}

Uint8List packDocx(
  String body, {
  Map<int, (String, Uint8List)> images = const {},
}) => packOffice(
  {
    '[Content_Types].xml': contentTypes(
      {
        '/word/document.xml': '$_word.document.main+xml',
        '/word/styles.xml': '$_word.styles+xml',
      },
      defaults: const {'png': 'image/png'},
    ),
    '_rels/.rels': relationships({
      'rId1': ('officeDocument', 'word/document.xml'),
    }),
    'word/_rels/document.xml.rels': relationships({
      'rId1': ('styles', 'styles.xml'),
      for (final MapEntry(:key, :value) in images.entries)
        'rId$key': ('image', 'media/${value.$1}.png'),
    }),
    'word/styles.xml':
        '<w:styles xmlns:w="$_main"><w:docDefaults><w:rPrDefault><w:rPr>'
        '<w:rFonts w:ascii="$docxFont" w:hAnsi="$docxFont" w:cs="$docxFont"/>'
        '<w:sz w:val="22"/><w:szCs w:val="22"/><w:lang w:val="ru-RU"/>'
        '</w:rPr></w:rPrDefault></w:docDefaults>'
        '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
        '</w:styles>',
    'word/document.xml':
        '<w:document xmlns:w="$_main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="$_drawing/wordprocessingDrawing">'
        '<w:body>$body'
        '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="850" '
        'w:header="708" w:footer="708" w:gutter="0"/></w:sectPr>'
        '</w:body></w:document>',
  },
  {for (final (name, bytes) in images.values) 'word/media/$name.png': bytes},
);
