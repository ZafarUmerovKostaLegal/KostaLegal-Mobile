import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/inventory_card.dart';
import '../../domain/inventory_logic.dart';
import 'export_photo.dart';

class PdfFonts {
  const PdfFonts({required this.regular, required this.bold});

  final ByteData regular;
  final ByteData bold;

  pw.ThemeData get theme => pw.ThemeData.withFont(
    base: pw.Font.ttf(regular),
    bold: pw.Font.ttf(bold),
  );
}

const _ink = PdfColor(0.12, 0.14, 0.18);
const _muted = PdfColor(0.4, 0.45, 0.52);
final _control = RegExp(r'[\x00-\x09\x0B-\x1F]');

Iterable<pw.Widget> _lines(
  String text,
  double size, {
  bool bold = false,
  PdfColor color = _ink,
}) => [
  for (final line in text.replaceAll(_control, '').split('\n'))
    pw.Text(
      line.isEmpty ? ' ' : line,
      overflow: pw.TextOverflow.span,
      style: pw.TextStyle(
        fontSize: size,
        lineSpacing: 2,
        color: color,
        fontWeight: bold ? pw.FontWeight.bold : null,
      ),
    ),
];

Future<Uint8List> buildCardPdf(
  InventoryCard card,
  ExportPhoto? photo,
  DateTime now,
  PdfFonts fonts,
) {
  final doc = pw.Document(title: card.title, creator: 'Kosta Legal');
  doc.addPage(
    pw.MultiPage(
      theme: fonts.theme,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(48),
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      build: (_) => [
        ..._lines(inventoryCardTitle, 11, color: _muted),
        pw.SizedBox(height: 6),
        ..._lines(card.title, 18, bold: true),
        pw.SizedBox(height: 10),
        if (photo != null)
          pw.Container(
            constraints: const pw.BoxConstraints(maxHeight: 220),
            margin: const pw.EdgeInsets.only(bottom: 14),
            alignment: pw.Alignment.centerLeft,
            child: pw.Image(
              pw.MemoryImage(photo.jpeg),
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.centerLeft,
            ),
          ),
        for (final (label, value) in card.fields) ...[
          ..._lines(label.toUpperCase(), 8, bold: true, color: _muted),
          ..._lines(value, 11),
          pw.SizedBox(height: 6),
        ],
        if (card.monitor.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          ..._lines('Характеристики монитора', 12, bold: true),
          ..._lines(card.monitor.join(' · '), 11),
          if (card.withoutVesa)
            ..._lines('Без крепления VESA', 10, color: _muted),
          pw.SizedBox(height: 6),
        ],
        if (card.notes.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          ..._lines('Описание / Заметки', 12, bold: true),
          ..._lines(card.notes, 11),
        ],
        pw.SizedBox(height: 10),
        ..._lines('Сформировано: ${inventoryTimestamp(now)}', 9, color: _muted),
      ],
    ),
  );
  return doc.save();
}
