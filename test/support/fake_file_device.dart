import 'package:flutter/widgets.dart';
import 'package:kosta_legal/core/files/file_device.dart';
import 'package:kosta_legal/core/files/file_view.dart';

class FakeFileDevice extends FileDevice {
  List<LocalFile> files = const [
    (path: '/scan.jpg', name: 'scan.jpg', size: 1000),
  ];
  final picks = <(FileSource, bool, bool)>[];
  final saved = <String>[];
  bool broken = false;

  @override
  Future<List<LocalFile>> pick(
    FileSource source, {
    bool several = false,
    List<String>? extensions,
  }) async {
    if (broken) throw StateError('picker');
    picks.add((source, several, extensions != null));
    return files;
  }

  @override
  Future<bool> save(FileContent content) async {
    if (broken) throw StateError('disk');
    saved.add(content.name);
    return true;
  }

  @override
  Widget pdf(FileContent content) => const Text('Страницы PDF');
}
