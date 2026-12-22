import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../domain/todo_models.dart';

abstract class TodoFiles {
  const TodoFiles();

  Future<List<TodoLocalFile>> pickAny();
  Future<TodoLocalFile?> pickImage();
  Future<TodoLocalFile?> pickJson();
  Future<bool> save(String name, Uint8List bytes);
}

class DeviceTodoFiles extends TodoFiles {
  const DeviceTodoFiles();

  Future<TodoLocalFile?> _local(PlatformFile? file) async {
    final path = file?.path;
    if (file == null || path == null) return null;
    return TodoLocalFile(
      path: path,
      name: file.name,
      size: await File(path).length(),
    );
  }

  @override
  Future<List<TodoLocalFile>> pickAny() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    return [for (final f in files) ?await _local(f)];
  }

  @override
  Future<TodoLocalFile?> pickImage() async => _local(
    await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'gif'],
    ),
  );

  @override
  Future<TodoLocalFile?> pickJson() async =>
      _local(await FilePicker.pickFile(type: FileType.any));

  @override
  Future<bool> save(String name, Uint8List bytes) async =>
      await FilePicker.saveFile(fileName: name, bytes: bytes) != null;
}
