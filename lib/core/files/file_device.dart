import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../widgets/adaptive_controls.dart';
import '../widgets/app_controls.dart';
import '../widgets/app_sheet.dart';
import 'file_view.dart';

enum FileSource { photo, file }

abstract class FileDevice {
  const FileDevice();

  Future<List<LocalFile>> pick(
    FileSource source, {
    bool several = false,
    List<String>? extensions,
  });

  Future<bool> save(FileContent content);

  Future<String?> pickText() async {
    final files = await pick(FileSource.file, extensions: const ['txt']);
    return files.isEmpty ? null : readText(files.first);
  }

  Future<String> readText(LocalFile file) => File(file.path).readAsString();

  Widget pdf(FileContent content);
}

class PlatformFileDevice extends FileDevice {
  const PlatformFileDevice();

  @override
  Future<List<LocalFile>> pick(
    FileSource source, {
    bool several = false,
    List<String>? extensions,
  }) async {
    final photo = source == FileSource.photo;
    final type = photo
        ? FileType.image
        : extensions == null
        ? FileType.any
        : FileType.custom;
    final allowed = photo ? null : extensions;
    final files = several
        ? await FilePicker.pickFiles(type: type, allowedExtensions: allowed)
        : [?await FilePicker.pickFile(type: type, allowedExtensions: allowed)];
    return [
      for (final file in files)
        if (file.path case final path? when path.isNotEmpty)
          (path: path, name: file.name, size: await File(path).length()),
    ];
  }

  @override
  Future<bool> save(FileContent content) async =>
      await FilePicker.saveFile(fileName: content.name, bytes: content.bytes) !=
      null;

  @override
  Widget pdf(FileContent content) {
    final dot = content.name.lastIndexOf('.');
    final name = dot > 0 ? content.name.substring(0, dot) : content.name;
    return PdfPreview(
      build: (_) => content.bytes,
      pdfFileName: '$name.pdf',
      canChangePageFormat: false,
      canChangeOrientation: false,
      canDebug: false,
      dynamicLayout: false,
      loadingWidget: const AppSpinner(),
      onError: (_, _) => const AppHint('Не удалось показать документ'),
    );
  }
}

typedef PickedFiles = ({List<LocalFile> files, String? error});

Future<PickedFiles> pickLocalFiles(
  BuildContext context,
  FileDevice device, {
  required String? Function(LocalFile file) problem,
  String title = 'Добавить файл',
  bool several = false,
  List<String>? extensions,
}) async {
  final source = await showAppActionSheet<FileSource>(
    context: context,
    title: title,
    icon: Icons.attach_file_rounded,
    actions: const [
      AppSheetActionItem(
        value: FileSource.photo,
        icon: Icons.image_outlined,
        label: 'Фото из галереи',
      ),
      AppSheetActionItem(
        value: FileSource.file,
        icon: Icons.insert_drive_file_outlined,
        label: 'Файл',
      ),
    ],
  );
  if (source == null) return (files: const <LocalFile>[], error: null);
  try {
    final picked = await device.pick(
      source,
      several: several,
      extensions: extensions,
    );
    final files = <LocalFile>[];
    String? error;
    for (final file in picked) {
      final reason = problem(file);
      if (reason == null) {
        files.add(file);
      } else {
        error ??= reason;
      }
    }
    return (files: files, error: error);
  } catch (_) {
    return (
      files: const <LocalFile>[],
      error: 'Не удалось открыть выбор файла',
    );
  }
}
