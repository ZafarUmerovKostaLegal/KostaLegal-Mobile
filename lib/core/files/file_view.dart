import 'dart:typed_data';

typedef LocalFile = ({String path, String name, int size});

typedef FileContent = ({String name, Uint8List bytes});

enum FileView { pdf, image, other }

FileView fileViewOf(Uint8List bytes) {
  bool at(int offset, List<int> mark) {
    if (bytes.length < offset + mark.length) return false;
    for (var i = 0; i < mark.length; i++) {
      if (bytes[offset + i] != mark[i]) return false;
    }
    return true;
  }

  if (at(0, '%PDF'.codeUnits)) return FileView.pdf;
  final image =
      at(0, const [0xFF, 0xD8, 0xFF]) ||
      at(0, const [0x89, 0x50, 0x4E, 0x47]) ||
      at(0, 'GIF8'.codeUnits) ||
      at(0, 'BM'.codeUnits) ||
      at(8, 'WEBP'.codeUnits) ||
      at(4, 'ftyphe'.codeUnits) ||
      at(4, 'ftypmif1'.codeUnits);
  return image ? FileView.image : FileView.other;
}
