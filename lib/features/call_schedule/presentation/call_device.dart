import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/call_models.dart';

abstract class CallDevice {
  const CallDevice();

  Future<bool> open(Uri uri);
  Future<CallLocalFile?> pickFile();
  Future<bool> save(CallDocument document);
}

class PlatformCallDevice extends CallDevice {
  const PlatformCallDevice();

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<CallLocalFile?> pickFile() async {
    final file = await FilePicker.pickFile();
    final path = file?.path;
    if (file == null || path == null || path.isEmpty) return null;
    return (path: path, name: file.name);
  }

  @override
  Future<bool> save(CallDocument document) async =>
      await FilePicker.saveFile(
        fileName: document.name,
        bytes: document.bytes,
      ) !=
      null;
}
