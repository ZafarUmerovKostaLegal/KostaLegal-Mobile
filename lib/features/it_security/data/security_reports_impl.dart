import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/security_logic.dart';
import '../domain/security_models.dart';
import '../domain/security_repository.dart';

const _ink = PdfColor(0.06, 0.09, 0.16);
final _control = RegExp(r'[\x00-\x1F\x7F]');

class SecurityReportsImpl implements SecurityReports {
  SecurityReportsImpl({AssetBundle? assets}) : _assets = assets ?? rootBundle;

  final AssetBundle _assets;

  @override
  Future<SecurityFile> pdf(SecurityReport report) async {
    final regular = await _assets.load('assets/fonts/Montserrat-Regular.ttf');
    final bold = await _assets.load('assets/fonts/Montserrat-Bold.ttf');
    return (
      name: report.fileName,
      bytes: await Isolate.run(() => _build(report.blocks, regular, bold)),
    );
  }
}

pw.Widget _line(String text, double size, {bool bold = false}) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 3),
  child: pw.Text(
    text.replaceAll(_control, ' '),
    style: pw.TextStyle(
      fontSize: size,
      color: _ink,
      fontWeight: bold ? pw.FontWeight.bold : null,
    ),
  ),
);

Future<Uint8List> _build(
  List<ReportBlock> blocks,
  ByteData regular,
  ByteData bold,
) {
  const title = 'Журнал защиты файлов';
  final document = pw.Document(title: title, creator: 'Kosta Legal');
  document.addPage(
    pw.MultiPage(
      maxPages: 200,
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(42),
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      theme: pw.ThemeData.withFont(
        base: pw.Font.ttf(regular),
        bold: pw.Font.ttf(bold),
      ),
      build: (_) => [
        _line(title, 16, bold: true),
        for (final block in blocks) ...[
          pw.SizedBox(height: 10),
          _line(block.heading, 11, bold: true),
          for (final line in block.lines) _line(line, 9),
        ],
      ],
    ),
  );
  return document.save();
}
