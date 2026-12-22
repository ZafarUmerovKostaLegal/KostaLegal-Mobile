import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

@immutable
class PickedFile {
  const PickedFile({
    required this.path,
    required this.name,
    required this.size,
  });

  final String path;
  final String name;

  final int size;

  bool get isImage => FileService.isImageName(name);
}

abstract final class FileService {
  static const _imageExtensions = {
    'png',
    'jpg',
    'jpeg',
    'gif',
    'webp',
    'bmp',
    'heic',
  };

  static bool isImageName(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return false;
    return _imageExtensions.contains(name.substring(dot + 1).toLowerCase());
  }

  static Future<PickedFile?> pickImage() async {
    try {
      final f = await FilePicker.pickFile(type: FileType.image);
      final path = f?.path;
      if (f == null || path == null) return null;
      return PickedFile(path: path, name: f.name, size: 0);
    } catch (e) {
      debugPrint('Файлы: не удалось открыть диалог выбора — $e');
      return null;
    }
  }

  static Future<List<PickedFile>> pickImages() => _pick(FileType.image);

  static Future<List<PickedFile>> pickFiles() => _pick(FileType.any);

  static Future<List<PickedFile>> _pick(FileType type) async {
    try {
      final files = await FilePicker.pickFiles(type: type);
      return [
        for (final f in files)
          if (f.path != null) PickedFile(path: f.path!, name: f.name, size: 0),
      ];
    } catch (e) {
      debugPrint('Файлы: не удалось открыть диалог выбора — $e');
      return const [];
    }
  }

  static Future<bool> open(String path) async {
    try {
      return await launchUrl(Uri.file(path));
    } catch (e) {
      debugPrint('Файлы: не удалось открыть $path — $e');
      return false;
    }
  }

  static Future<bool> save(String name, Uint8List bytes) async {
    try {
      final uri = await FilePicker.saveFile(fileName: name, bytes: bytes);
      return uri != null;
    } catch (e) {
      debugPrint('Файлы: не удалось сохранить $name — $e');
      return false;
    }
  }
}
