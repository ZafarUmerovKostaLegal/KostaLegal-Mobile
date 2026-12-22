import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';

import '../domain/equipment_qr.dart';
import '../domain/inventory_card.dart';
import '../domain/inventory_models.dart';
import '../domain/inventory_repository.dart';
import 'export/card_docx.dart';
import 'export/card_pdf.dart';
import 'export/category_xlsx.dart';
import 'export/export_photo.dart';
import 'export/qr_stickers_pdf.dart';

class InventoryExporterImpl implements InventoryExporter {
  InventoryExporterImpl({AssetBundle? assets, DateTime Function()? clock})
    : _assets = assets ?? rootBundle,
      _clock = clock ?? DateTime.now;

  final AssetBundle _assets;
  final DateTime Function() _clock;

  Future<PdfFonts> _fonts() async => PdfFonts(
    regular: await _assets.load('assets/fonts/Montserrat-Regular.ttf'),
    bold: await _assets.load('assets/fonts/Montserrat-Bold.ttf'),
  );

  @override
  Future<InventoryDocument> card(
    InventoryCardInput input,
    InventoryCardFormat format, {
    Uint8List? photo,
  }) async {
    final now = _clock();
    final name = '${inventoryCardFileStem(input.item)}.${format.extension}';
    if (format == InventoryCardFormat.txt) {
      return InventoryDocument(
        name: name,
        bytes: utf8.encode(buildInventoryCardText(input, now)),
      );
    }
    final card = buildInventoryCard(input, now);
    final picture = photo == null ? null : await prepareExportPhoto(photo);
    if (format == InventoryCardFormat.docx) {
      return InventoryDocument(
        name: name,
        bytes: buildCardDocx(card, picture, now),
      );
    }
    final fonts = await _fonts();
    return InventoryDocument(
      name: name,
      bytes: await Isolate.run(() => buildCardPdf(card, picture, now, fonts)),
    );
  }

  @override
  Future<InventoryDocument> sheet(InventorySheetInput input) async {
    final now = _clock();
    final category = input.categoryName;
    final rows = buildInventorySheetRows(input, now);
    return InventoryDocument(
      name: inventorySheetFileName(category, now),
      bytes: await Isolate.run(() => buildCategoryXlsx(category, rows, now)),
    );
  }

  @override
  Future<InventoryDocument> qrStickers() async {
    final fonts = await _fonts();
    return InventoryDocument(
      name: 'qr_tehnika_1-$equipmentQrCount.pdf',
      bytes: await Isolate.run(
        () => buildQrStickersPdf(equipmentQrCodes(), fonts),
      ),
    );
  }
}
