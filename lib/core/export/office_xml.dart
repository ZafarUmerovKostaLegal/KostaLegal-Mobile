import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

const xmlHeader = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

final _forbidden = RegExp(
  '[\x00-\x08\x0B\x0C\x0E-\x1F\uFFFE\uFFFF]|'
  '[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]',
);

String xmlText(String value) => value
    .replaceAll(_forbidden, '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

Uint8List packOffice(Map<String, String> parts, [Map<String, Uint8List>? raw]) {
  final archive = Archive();
  for (final part in parts.entries) {
    archive.addFile(
      ArchiveFile.bytes(part.key, utf8.encode('$xmlHeader${part.value}')),
    );
  }
  for (final part in raw?.entries ?? <MapEntry<String, Uint8List>>[]) {
    archive.addFile(ArchiveFile.bytes(part.key, part.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

String contentTypes(
  Map<String, String> overrides, {
  Map<String, String> defaults = const {},
}) {
  final types = {
    'rels': 'application/vnd.openxmlformats-package.relationships+xml',
    'xml': 'application/xml',
    ...defaults,
  };
  return '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '${types.entries.map((e) => '<Default Extension="${e.key}" ContentType="${e.value}"/>').join()}'
      '${overrides.entries.map((e) => '<Override PartName="${e.key}" ContentType="${e.value}"/>').join()}'
      '</Types>';
}

String relationships(Map<String, (String, String)> items) =>
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '${items.entries.map((e) => '<Relationship Id="${e.key}" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/${e.value.$1}" '
        'Target="${e.value.$2}"/>').join()}'
    '</Relationships>';
