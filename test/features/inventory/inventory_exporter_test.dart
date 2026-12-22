import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/inventory/data/export/card_pdf.dart';
import 'package:kosta_legal/features/inventory/data/export/qr_stickers_pdf.dart';
import 'package:kosta_legal/features/inventory/data/inventory_exporter_impl.dart';
import 'package:kosta_legal/features/inventory/domain/equipment_qr.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_card.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_models.dart';
import 'package:xml/xml.dart';

import 'inventory_test_support.dart';

class _DiskAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(await File(key).readAsBytes());
}

Map<String, XmlDocument> _parts(Uint8List bytes) => {
  for (final file in ZipDecoder().decodeBytes(bytes))
    if (file.name.endsWith('.xml') || file.name.endsWith('.rels'))
      file.name: XmlDocument.parse(utf8.decode(file.readBytes()!)),
};

void _keep(InventoryDocument document) {
  final dir = Platform.environment['EXPORT_DIR'];
  if (dir != null) {
    File('$dir/${document.name}').writeAsBytesSync(document.bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final exporter = InventoryExporterImpl(
    assets: _DiskAssets(),
    clock: () => testNow,
  );
  final item = testItem(
    name: 'Монитор "A&B" <27>',
    number: 'mnx29',
    equipmentClass: 'A',
    description: 'panel: IPS\nvesa: no\n---\nСтрока 1\nСтрока 2\u0001',
  );
  final card = InventoryCardInput(
    item: item,
    categoryName: 'Мониторы',
    statusLabel: 'На складе',
    assigneeLabel: 'Иван Петров',
  );

  test('TXT повторяет карточку', () async {
    final file = await exporter.card(card, InventoryCardFormat.txt);
    expect(file.name, 'mnx29_Монитор_A&B_27.txt');
    expect(utf8.decode(file.bytes), contains('Закреплено за: Иван Петров'));
  });

  test('Word — корректный архив с текстом и фото', () async {
    final file = await exporter.card(
      card,
      InventoryCardFormat.docx,
      photo: testPng,
    );
    _keep(file);
    final parts = _parts(file.bytes);
    final text = parts['word/document.xml']!.innerText;
    expect(text, contains('Монитор "A&B" <27>'));
    expect(text, contains('Без крепления VESA'));
    expect(text, contains('Строка 2'));
    expect(
      parts['word/_rels/document.xml.rels']!.toXmlString(),
      contains('media/photo.jpg'),
    );
    expect(
      ZipDecoder().decodeBytes(file.bytes).map((f) => f.name),
      contains('word/media/photo.jpg'),
    );
  });

  test('PDF собирается с фото и без, битое фото не мешает', () async {
    for (final photo in [null, testPng, Uint8List(3)]) {
      final file = await exporter.card(
        card,
        InventoryCardFormat.pdf,
        photo: photo,
      );
      _keep(file);
      expect(ascii.decode(file.bytes.sublist(0, 5)), '%PDF-');
      expect(file.bytes.length, greaterThan(3000));
    }
  });

  test('длинные заметки не ломают PDF', () async {
    final file = await exporter.card(
      InventoryCardInput(
        item: testItem(description: 'слово ' * 4000),
        statusLabel: 'На складе',
      ),
      InventoryCardFormat.pdf,
    );
    expect(file.bytes, isNotEmpty);
  });

  test('Excel содержит заголовок, колонки, строки и подвал', () async {
    final file = await exporter.sheet(
      InventorySheetInput(
        categoryName: 'Мониторы [офис]',
        items: [
          item,
          testItem(uuid: 'u2', name: 'Второй'),
        ],
        statusLabel: (_) => 'На складе',
        assigneeLabel: (_) => '',
      ),
    );
    _keep(file);
    expect(file.name, 'inventory_Мониторы_[офис]_2026-12-17.xlsx');
    final parts = _parts(file.bytes);
    final sheet = parts['xl/worksheets/sheet1.xml']!;
    final rows = sheet.findAllElements('row').toList();
    expect(rows.length, 5);
    expect(rows.first.innerText, 'Инвентаризация — Мониторы [офис] (2)');
    expect(rows[1].findElements('c').length, 17);
    expect(rows[2].innerText, contains('Монитор "A&B" <27>'));
    expect(rows.last.innerText, startsWith('Сформировано: 17.12.2026'));
    expect(
      parts['xl/workbook.xml']!
          .findAllElements('sheet')
          .single
          .getAttribute('name'),
      'Мониторы  офис',
    );
  });

  test('наклейки QR занимают 21 лист A4', () async {
    final file = await exporter.qrStickers();
    _keep(file);
    final text = latin1.decode(file.bytes);
    expect(RegExp(r'/Type\s*/Page\b').allMatches(text).length, 21);
  });

  test('на листе помещаются все 24 наклейки', () async {
    final assets = _DiskAssets();
    final bytes = await buildQrStickersPdf(
      equipmentQrCodes().take(equipmentQrPerPage).toList(),
      PdfFonts(
        regular: await assets.load('assets/fonts/Montserrat-Regular.ttf'),
        bold: await assets.load('assets/fonts/Montserrat-Bold.ttf'),
      ),
      compress: false,
    );
    expect(RegExp(r'\bBT\b').allMatches(latin1.decode(bytes)).length, 24);
  });
}
