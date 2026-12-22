import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../domain/inventory_logic.dart';
import '../domain/inventory_models.dart';

abstract class InventoryFiles {
  const InventoryFiles();

  Future<InventoryLocalFile?> pickImage();
  Future<bool> save(InventoryDocument document);
  Future<void> printDocument(InventoryDocument document);
}

class DeviceInventoryFiles extends InventoryFiles {
  const DeviceInventoryFiles();

  @override
  Future<InventoryLocalFile?> pickImage() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: inventoryPhotoExtensions,
    );
    final path = file?.path;
    if (file == null || path == null) return null;
    return InventoryLocalFile(
      path: path,
      name: file.name,
      size: await File(path).length(),
    );
  }

  @override
  Future<bool> save(InventoryDocument document) async =>
      await FilePicker.saveFile(
        fileName: document.name,
        bytes: document.bytes,
      ) !=
      null;

  @override
  Future<void> printDocument(InventoryDocument document) => Printing.layoutPdf(
    name: document.name,
    format: PdfPageFormat.a4,
    onLayout: (_) => document.bytes,
  );
}
