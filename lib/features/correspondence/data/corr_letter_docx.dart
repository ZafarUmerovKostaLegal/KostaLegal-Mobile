import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';

import '../../../core/export/office_xml.dart';
import '../domain/corr_letter.dart';

const _muted = '64748B';
const _emuPerPixel = 9525;
const _drawing = 'http://schemas.openxmlformats.org/drawingml/2006';
const _font = 'Calibri Light';
const _contacts = [
  '18 Anhor buyi str.,',
  'Tashkent, 100011, Uzbekistan',
  'tel.: +998 71 209 02 40',
  'info@kostalegal.com',
  'www.kostalegal.com',
];

String _run(
  String text, {
  int size = 22,
  bool bold = false,
  bool italic = false,
  String? color,
}) =>
    '<w:r><w:rPr>'
    '<w:rFonts w:ascii="$_font" w:hAnsi="$_font" w:cs="$_font"/>'
    '${bold ? '<w:b/>' : ''}${italic ? '<w:i/>' : ''}'
    '${color == null ? '' : '<w:color w:val="$color"/>'}'
    '<w:sz w:val="$size"/><w:szCs w:val="$size"/>'
    '</w:rPr><w:t xml:space="preserve">${xmlText(text)}</w:t></w:r>';

String _paragraph(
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

String _picture(int id, String name, int width, int height) {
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

String _header(bool logo) {
  String cell(int width, String content) =>
      '<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>'
      '<w:vAlign w:val="top"/></w:tcPr>$content</w:tc>';
  final mark = logo
      ? _picture(2, 'Kosta Legal', 200, 100)
      : _run('KOSTA LEGAL', size: 32, bold: true);
  return '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/>'
      '<w:tblLayout w:type="fixed"/></w:tblPr>'
      '<w:tblGrid><w:gridCol w:w="5374"/><w:gridCol w:w="4962"/></w:tblGrid>'
      '<w:tr>${cell(5374, _paragraph(mark, line: 240))}'
      '${cell(4962, [for (final line in _contacts) _paragraph(_run(line, size: 16, color: _muted), line: 240, align: 'right')].join())}</w:tr></w:tbl>';
}

Uint8List letterQrPng(String url) {
  final code = QrImage(
    QrCode.fromData(data: url, errorCorrectLevel: QrErrorCorrectLevel.M),
  );
  const scale = 8;
  const quiet = 4;
  final side = (code.moduleCount + quiet * 2) * scale;
  final picture = img.Image(width: side, height: side)
    ..clear(img.ColorRgb8(255, 255, 255));
  final ink = img.ColorRgb8(15, 23, 42);
  for (var row = 0; row < code.moduleCount; row++) {
    for (var column = 0; column < code.moduleCount; column++) {
      if (!code.isDark(row, column)) continue;
      final x = (column + quiet) * scale;
      final y = (row + quiet) * scale;
      img.fillRect(
        picture,
        x1: x,
        y1: y,
        x2: x + scale - 1,
        y2: y + scale - 1,
        color: ink,
      );
    }
  }
  return img.encodePng(picture);
}

Uint8List buildLetterDocx(
  CorrLetter letter, {
  Uint8List? logo,
  String qrUrl = '',
}) {
  final attention = letter.attention.trim();
  final qr = qrUrl.isEmpty ? null : letterQrPng(qrUrl);
  final body = [
    _header(logo != null),
    _paragraph(_run('Исх. № —', italic: true, color: _muted), before: 280),
    _paragraph(
      _run('Дата: ${corrLetterDate(letter.date)}', italic: true, color: _muted),
      after: 240,
    ),
    _paragraph(_run(letter.recipient.trim(), bold: true)),
    for (final line in corrLetterLines(letter.address)) _paragraph(_run(line)),
    if (attention.isNotEmpty)
      _paragraph(_run('Уважаемый(ая) $attention,'), before: 200, after: 120)
    else
      _paragraph('', after: 80),
    for (final line in corrLetterLines(letter.text))
      _paragraph(_run(line), after: 120),
    _paragraph(_run('С уважением,'), before: 240, after: 360, keep: true),
    _paragraph(
      _run('_________________________', color: '666666'),
      after: 60,
      keep: true,
    ),
    _paragraph(_run(letter.signatory.trim()), keep: true),
    _paragraph(_run(letter.position.trim())),
    if (qr != null) ...[
      _paragraph(
        _picture(3, 'Скачать документ', 120, 120),
        before: 360,
        after: 40,
        line: 240,
        align: 'center',
        keep: true,
      ),
      _paragraph(
        _run('Скачать документ', size: 14, color: _muted),
        align: 'center',
      ),
    ],
  ];
  const word = 'application/vnd.openxmlformats-officedocument.wordprocessingml';
  const main = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
  return packOffice(
    {
      '[Content_Types].xml': contentTypes(
        {
          '/word/document.xml': '$word.document.main+xml',
          '/word/styles.xml': '$word.styles+xml',
        },
        defaults: const {'png': 'image/png'},
      ),
      '_rels/.rels': relationships({
        'rId1': ('officeDocument', 'word/document.xml'),
      }),
      'word/_rels/document.xml.rels': relationships({
        'rId1': ('styles', 'styles.xml'),
        if (logo != null) 'rId2': ('image', 'media/logo.png'),
        if (qr != null) 'rId3': ('image', 'media/qr.png'),
      }),
      'word/styles.xml':
          '<w:styles xmlns:w="$main"><w:docDefaults><w:rPrDefault><w:rPr>'
          '<w:rFonts w:ascii="$_font" w:hAnsi="$_font" w:cs="$_font"/>'
          '<w:sz w:val="22"/><w:szCs w:val="22"/><w:lang w:val="ru-RU"/>'
          '</w:rPr></w:rPrDefault></w:docDefaults>'
          '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
          '</w:styles>',
      'word/document.xml':
          '<w:document xmlns:w="$main" '
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
          'xmlns:wp="$_drawing/wordprocessingDrawing">'
          '<w:body>${body.join()}'
          '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
          '<w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="850" '
          'w:header="708" w:footer="708" w:gutter="0"/></w:sectPr>'
          '</w:body></w:document>',
    },
    {'word/media/logo.png': ?logo, 'word/media/qr.png': ?qr},
  );
}
