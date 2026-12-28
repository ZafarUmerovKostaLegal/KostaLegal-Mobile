import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:qr/qr.dart';

import '../../../core/export/docx.dart';
import '../domain/corr_letter.dart';

const _muted = '64748B';
const _contacts = [
  '18 Anhor buyi str.,',
  'Tashkent, 100011, Uzbekistan',
  'tel.: +998 71 209 02 40',
  'info@kostalegal.com',
  'www.kostalegal.com',
];

String _header(bool logo) {
  String cell(int width, String content) =>
      '<w:tc><w:tcPr><w:tcW w:w="$width" w:type="dxa"/>'
      '<w:vAlign w:val="top"/></w:tcPr>$content</w:tc>';
  final mark = logo
      ? docxPicture(2, 'Kosta Legal', 200, 100)
      : docxRun('KOSTA LEGAL', size: 32, bold: true);
  return '<w:tbl><w:tblPr><w:tblW w:w="5000" w:type="pct"/>'
      '<w:tblLayout w:type="fixed"/></w:tblPr>'
      '<w:tblGrid><w:gridCol w:w="5374"/><w:gridCol w:w="4962"/></w:tblGrid>'
      '<w:tr>${cell(5374, docxParagraph(mark, line: 240))}'
      '${cell(4962, [for (final line in _contacts) docxParagraph(docxRun(line, size: 16, color: _muted), line: 240, align: 'right')].join())}</w:tr></w:tbl>';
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
    docxParagraph(
      docxRun('Исх. № —', italic: true, color: _muted),
      before: 280,
    ),
    docxParagraph(
      docxRun(
        'Дата: ${corrLetterDate(letter.date)}',
        italic: true,
        color: _muted,
      ),
      after: 240,
    ),
    docxParagraph(docxRun(letter.recipient.trim(), bold: true)),
    for (final line in corrLetterLines(letter.address))
      docxParagraph(docxRun(line)),
    if (attention.isNotEmpty)
      docxParagraph(
        docxRun('Уважаемый(ая) $attention,'),
        before: 200,
        after: 120,
      )
    else
      docxParagraph('', after: 80),
    for (final line in corrLetterLines(letter.text))
      docxParagraph(docxRun(line), after: 120),
    docxParagraph(docxRun('С уважением,'), before: 240, after: 360, keep: true),
    docxParagraph(
      docxRun('_________________________', color: '666666'),
      after: 60,
      keep: true,
    ),
    docxParagraph(docxRun(letter.signatory.trim()), keep: true),
    docxParagraph(docxRun(letter.position.trim())),
    if (qr != null) ...[
      docxParagraph(
        docxPicture(3, 'Скачать документ', 120, 120),
        before: 360,
        after: 40,
        line: 240,
        align: 'center',
        keep: true,
      ),
      docxParagraph(
        docxRun('Скачать документ', size: 14, color: _muted),
        align: 'center',
      ),
    ],
  ];
  return packDocx(
    body.join(),
    images: {
      if (logo != null) 2: ('logo', logo),
      if (qr != null) 3: ('qr', qr),
    },
  );
}
