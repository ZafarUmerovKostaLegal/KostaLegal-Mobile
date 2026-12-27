import 'dart:math';
import 'dart:typed_data';

import '../../domain/inventory_card.dart';
import '../../domain/inventory_logic.dart';
import 'export_photo.dart';
import '../../../../core/export/office_xml.dart';

const _muted = '64748B';
const _emuPerPixel = 9525;
const _drawing = 'http://schemas.openxmlformats.org/drawingml/2006';

String _run(String text, int size, {bool bold = false, String? color}) {
  final lines = text
      .split('\n')
      .map((line) => '<w:t xml:space="preserve">${xmlText(line)}</w:t>');
  return '<w:r><w:rPr>'
      '<w:rFonts w:ascii="Calibri" w:hAnsi="Calibri" w:cs="Calibri"/>'
      '${bold ? '<w:b/>' : ''}'
      '${color == null ? '' : '<w:color w:val="$color"/>'}'
      '<w:sz w:val="$size"/><w:szCs w:val="$size"/>'
      '</w:rPr>${lines.join('<w:br/>')}</w:r>';
}

String _paragraph(
  String content, {
  int before = 0,
  int after = 0,
  String style = '',
}) =>
    '<w:p><w:pPr>$style'
    '<w:spacing w:before="$before" w:after="$after"/></w:pPr>$content</w:p>';

String _picture(ExportPhoto photo) {
  final scale = min(1.0, 480 / photo.width);
  final cx = (photo.width * scale).round() * _emuPerPixel;
  final cy = (photo.height * scale).round() * _emuPerPixel;
  return '<w:r><w:drawing>'
      '<wp:inline distT="0" distB="0" distL="0" distR="0">'
      '<wp:extent cx="$cx" cy="$cy"/><wp:docPr id="1" name="Фото"/>'
      '<a:graphic xmlns:a="$_drawing/main"><a:graphicData uri="$_drawing/picture">'
      '<pic:pic xmlns:pic="$_drawing/picture">'
      '<pic:nvPicPr><pic:cNvPr id="1" name="photo.jpg"/><pic:cNvPicPr/></pic:nvPicPr>'
      '<pic:blipFill><a:blip r:embed="rId2"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
      '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="$cx" cy="$cy"/></a:xfrm>'
      '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr>'
      '</pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>';
}

Uint8List buildCardDocx(InventoryCard card, ExportPhoto? photo, DateTime now) {
  final body = [
    _paragraph(_run(inventoryCardTitle, 20, color: _muted), after: 120),
    _paragraph(
      _run(card.title, 32, bold: true),
      after: 200,
      style: '<w:pStyle w:val="Heading1"/>',
    ),
    if (photo != null) _paragraph(_picture(photo), after: 200),
    for (final (label, value) in card.fields) ...[
      _paragraph(
        _run(label.toUpperCase(), 16, bold: true, color: _muted),
        before: 80,
      ),
      _paragraph(_run(value, 22), after: 80),
    ],
    if (card.monitor.isNotEmpty) ...[
      _paragraph(
        _run('Характеристики монитора', 24, bold: true),
        before: 160,
        after: 80,
      ),
      _paragraph(_run(card.monitor.join(' · '), 22), after: 60),
      if (card.withoutVesa)
        _paragraph(_run('Без крепления VESA', 20, color: _muted), after: 80),
    ],
    if (card.notes.isNotEmpty) ...[
      _paragraph(
        _run('Описание / Заметки', 24, bold: true),
        before: 160,
        after: 80,
      ),
      _paragraph(_run(card.notes, 22), after: 80),
    ],
    _paragraph(
      _run('Сформировано: ${inventoryTimestamp(now)}', 18, color: _muted),
      before: 200,
    ),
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
        defaults: const {'jpg': 'image/jpeg'},
      ),
      '_rels/.rels': relationships({
        'rId1': ('officeDocument', 'word/document.xml'),
      }),
      'word/_rels/document.xml.rels': relationships({
        'rId1': ('styles', 'styles.xml'),
        if (photo != null) 'rId2': ('image', 'media/photo.jpg'),
      }),
      'word/styles.xml':
          '<w:styles xmlns:w="$main">'
          '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>'
          '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/>'
          '<w:basedOn w:val="Normal"/><w:pPr><w:keepNext/><w:outlineLvl w:val="0"/></w:pPr></w:style>'
          '</w:styles>',
      'word/document.xml':
          '<w:document xmlns:w="$main" '
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
          'xmlns:wp="$_drawing/wordprocessingDrawing">'
          '<w:body>${body.join()}'
          '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
          '<w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" '
          'w:header="708" w:footer="708" w:gutter="0"/></w:sectPr>'
          '</w:body></w:document>',
    },
    {if (photo != null) 'word/media/photo.jpg': photo.jpeg},
  );
}
