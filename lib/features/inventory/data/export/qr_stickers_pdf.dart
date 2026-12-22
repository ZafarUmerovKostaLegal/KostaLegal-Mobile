import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr/qr.dart';

import '../../domain/equipment_qr.dart';
import 'card_pdf.dart';

const _mm = PdfPageFormat.mm;
const _columns = 4;
const _quiet = 4;
const _ink = PdfColor.fromInt(0xFF0F172A);

Future<Uint8List> buildQrStickersPdf(
  List<String> codes,
  PdfFonts fonts, {
  bool compress = true,
}) {
  final doc = pw.Document(
    title: 'QR для техники',
    creator: 'Kosta Legal',
    compress: compress,
  );
  final theme = fonts.theme;
  for (var i = 0; i < codes.length; i += equipmentQrPerPage) {
    final page = codes.skip(i).take(equipmentQrPerPage).toList();
    doc.addPage(
      pw.Page(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            for (final (n, code) in page.indexed)
              pw.Positioned(
                left: (13 + (n % _columns) * 48) * _mm,
                top: (10 + (n ~/ _columns) * 46) * _mm,
                child: _sticker(code),
              ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}

pw.Widget _sticker(String code) => pw.Container(
  width: 40 * _mm,
  height: 40 * _mm,
  decoration: pw.BoxDecoration(
    border: pw.Border.all(
      width: 0.2 * _mm,
      color: const PdfColor.fromInt(0xFFCBD5E1),
      style: pw.BorderStyle.dashed,
    ),
  ),
  child: pw.Column(
    mainAxisAlignment: pw.MainAxisAlignment.center,
    children: [
      pw.CustomPaint(
        size: const PdfPoint(32 * _mm, 32 * _mm),
        painter: (canvas, size) => _paintQr(canvas, size, code),
      ),
      pw.SizedBox(height: 0.6 * _mm),
      pw.Text(code, style: const pw.TextStyle(fontSize: 7, color: _ink)),
    ],
  ),
);

void _paintQr(PdfGraphics canvas, PdfPoint size, String code) {
  final image = QrImage(
    QrCode.fromData(
      data: equipmentQrUrl(code),
      errorCorrectLevel: QrErrorCorrectLevel.M,
    ),
  );
  final count = image.moduleCount;
  final step = size.x / (count + _quiet * 2);
  canvas.setFillColor(_ink);
  for (var row = 0; row < count; row++) {
    var col = 0;
    while (col < count) {
      if (!image.isDark(row, col)) {
        col++;
        continue;
      }
      final from = col;
      while (col < count && image.isDark(row, col)) {
        col++;
      }
      canvas.drawRect(
        (from + _quiet) * step,
        size.y - (row + _quiet + 1) * step,
        (col - from) * step,
        step,
      );
    }
  }
  canvas.fillPath();
}
