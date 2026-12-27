import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

typedef OfficePart = ({String title, List<List<String>> rows});

const int _partLimit = 24 * 1024 * 1024;
const int officeRowLimit = 5000;

final _entity = RegExp(r'&(#x[0-9a-fA-F]+|#\d+|\w+);');
const _entities = {'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'"};

String _plain(String text) => text.replaceAllMapped(_entity, (match) {
  final name = match[1]!;
  final code = name.startsWith('#x')
      ? int.tryParse(name.substring(2), radix: 16)
      : name.startsWith('#')
      ? int.tryParse(name.substring(1))
      : null;
  if (code != null && code > 0 && code <= 0x10FFFF) {
    return String.fromCharCode(code);
  }
  return _entities[name] ?? match[0]!;
});

String? _attribute(String tag, String name) {
  final match = RegExp('\\s$name="([^"]*)"').firstMatch(tag);
  return match == null ? null : _plain(match[1]!);
}

List<OfficePart>? readOfficeText(Uint8List bytes) {
  try {
    final files = ZipDecoder().decodeBytes(bytes);
    String? read(String name) {
      final file = files.findFile(name);
      if (file == null || file.size > _partLimit) return null;
      final content = file.readBytes();
      return content == null
          ? null
          : utf8.decode(content, allowMalformed: true);
    }

    if (read('word/document.xml') case final document?) {
      return [(title: '', rows: _paragraphs(document, 'w'))];
    }
    if (read('xl/workbook.xml') case final workbook?) {
      return _sheets(workbook, read);
    }
    final slides = <OfficePart>[];
    for (var i = 1; read('ppt/slides/slide$i.xml') != null; i++) {
      slides.add((
        title: 'Слайд $i',
        rows: _paragraphs(read('ppt/slides/slide$i.xml')!, 'a'),
      ));
    }
    return slides.isEmpty ? null : slides;
  } catch (_) {
    return null;
  }
}

List<List<String>> _paragraphs(String xml, String prefix) {
  final tokens = RegExp(
    '<$prefix:t(?:\\s[^>]*)?>([^<]*)</$prefix:t>'
    '|<$prefix:(tab|br|cr)(?:\\s[^>]*)?/>'
    '|</$prefix:(p|tc|tr)>'
    '|<$prefix:(tr)(?:\\s[^>]*)?>',
  );
  final rows = <List<String>>[];
  final text = StringBuffer();
  List<String>? cells;
  var depth = 0;
  String take() {
    final value = text.toString().trim();
    text.clear();
    return value;
  }

  for (final token in tokens.allMatches(xml)) {
    if (rows.length >= officeRowLimit) break;
    if (token[1] case final part?) {
      text.write(_plain(part));
    } else if (token[2] case final space?) {
      text.write(space == 'tab' ? '\t' : '\n');
    } else if (token[4] != null) {
      if (depth++ == 0) cells = [];
    } else {
      switch (token[3]) {
        case 'p' when depth == 0:
          final value = take();
          if (value.isNotEmpty) rows.add([value]);
        case 'p':
          text.write('\n');
        case 'tc' when depth == 1:
          cells?.add(take());
        case 'tr' when depth > 0:
          if (--depth == 0) {
            if (cells != null && cells.any((cell) => cell.isNotEmpty)) {
              rows.add(cells);
            }
            cells = null;
          }
      }
    }
  }
  final rest = take();
  if (rest.isNotEmpty) rows.add([rest]);
  return rows;
}

final _run = RegExp(r'<t(?:\s[^>]*)?>([^<]*)</t>');
final _shared = RegExp(r'<si>(.*?)</si>', dotAll: true);
final _phonetic = RegExp(r'<rPh\b.*?</rPh>', dotAll: true);
final _sheet = RegExp(r'<sheet\s[^>]*>');
final _relation = RegExp(r'<Relationship\s[^>]*>');
final _row = RegExp(r'<row(?:\s[^>]*)?>(.*?)</row>', dotAll: true);
final _cell = RegExp(r'<c(\s[^>]*?)?(?:/>|>(.*?)</c>)', dotAll: true);
final _value = RegExp(r'<v(?:\s[^>]*)?>([^<]*)</v>');

String _runs(String xml) => [
  for (final run in _run.allMatches(xml.replaceAll(_phonetic, '')))
    _plain(run[1]!),
].join();

int _column(String reference) {
  var column = 0;
  for (final unit in reference.codeUnits) {
    if (unit < 65 || unit > 90) break;
    column = column * 26 + unit - 64;
  }
  return column - 1;
}

List<OfficePart> _sheets(String workbook, String? Function(String name) read) {
  final strings = [
    for (final item in _shared.allMatches(read('xl/sharedStrings.xml') ?? ''))
      _runs(item[1]!),
  ];
  final dates = _dateStyles(read('xl/styles.xml') ?? '');
  final targets = {
    for (final item in _relation.allMatches(
      read('xl/_rels/workbook.xml.rels') ?? '',
    ))
      _attribute(item[0]!, 'Id'): _attribute(item[0]!, 'Target') ?? '',
  };
  final parts = <OfficePart>[];
  for (final sheet in _sheet.allMatches(workbook)) {
    if (_attribute(sheet[0]!, 'state') case 'hidden' || 'veryHidden') continue;
    final target = targets[_attribute(sheet[0]!, 'r:id')] ?? '';
    final xml = read(
      target.startsWith('/') ? target.substring(1) : 'xl/$target',
    );
    if (xml == null) continue;
    parts.add((
      title: _attribute(sheet[0]!, 'name') ?? '',
      rows: _rows(xml, strings, dates),
    ));
  }
  return parts;
}

Set<int> _dateStyles(String styles) {
  final custom = {
    for (final format in RegExp(r'<numFmt\s[^>]*>').allMatches(styles))
      if (RegExp(r'[ymd]', caseSensitive: false).hasMatch(
        (_attribute(format[0]!, 'formatCode') ?? '').replaceAll(
          RegExp(r'"[^"]*"|\[[^\]]*\]|\\.'),
          '',
        ),
      ))
        _attribute(format[0]!, 'numFmtId'),
  };
  final formats = RegExp(
    r'<cellXfs\b.*?</cellXfs>',
    dotAll: true,
  ).firstMatch(styles)?[0];
  final dates = <int>{};
  var index = 0;
  for (final format in RegExp(r'<xf\s[^>]*>').allMatches(formats ?? '')) {
    final id = _attribute(format[0]!, 'numFmtId');
    final number = int.tryParse(id ?? '') ?? 0;
    if ((number >= 14 && number <= 17) || number == 22 || custom.contains(id)) {
      dates.add(index);
    }
    index++;
  }
  return dates;
}

String _date(String value) {
  final days = double.tryParse(value);
  if (days == null || days < 1 || days > 2958465) return value;
  final date = DateTime.utc(
    1899,
    12,
    30,
  ).add(Duration(minutes: (days * 24 * 60).round()));
  String two(int number) => '$number'.padLeft(2, '0');
  final day = '${two(date.day)}.${two(date.month)}.${date.year}';
  return date.hour == 0 && date.minute == 0
      ? day
      : '$day ${two(date.hour)}:${two(date.minute)}';
}

String _number(String value) {
  final number = double.tryParse(value);
  if (number == null || value.length < 12) return value;
  return number == number.roundToDouble() && number.abs() < 1e15
      ? '${number.round()}'
      : '${double.parse(number.toStringAsPrecision(12))}';
}

List<List<String>> _rows(String xml, List<String> strings, Set<int> dates) {
  final rows = <List<String>>[];
  for (final row in _row.allMatches(xml)) {
    if (rows.length >= officeRowLimit) break;
    final cells = <String>[];
    for (final cell in _cell.allMatches(row[1]!)) {
      final tag = cell[1] ?? '';
      final body = cell[2] ?? '';
      final column = _column(_attribute(tag, 'r') ?? '');
      final raw = _plain(_value.firstMatch(body)?[1] ?? '');
      final value = switch (_attribute(tag, 't')) {
        's' => switch (int.tryParse(raw)) {
          final index? when index >= 0 && index < strings.length =>
            strings[index],
          _ => '',
        },
        'inlineStr' => _runs(body),
        'b' => raw == '1' ? 'Да' : 'Нет',
        'str' || 'e' => raw,
        _ =>
          dates.contains(int.tryParse(_attribute(tag, 's') ?? ''))
              ? _date(raw)
              : _number(raw),
      };
      while (cells.length < column && column < 200) {
        cells.add('');
      }
      if (cells.length < 200) cells.add(value);
    }
    while (cells.isNotEmpty && cells.last.isEmpty) {
      cells.removeLast();
    }
    if (cells.isNotEmpty) rows.add(cells);
  }
  return rows;
}

const _cp1251 =
    'ЂЃ‚ѓ„…†‡€‰Љ‹ЊЌЋЏђ‘’“”•–—\u0098™љ›њќћџ'
    '\u00a0ЎўЈ¤Ґ¦§Ё©Є«¬\u00ad®Ї°±Ііґµ¶·ё№є»јЅѕї';

String decodeFileText(Uint8List bytes) {
  if (bytes.length >= 2) {
    final little = bytes[0] == 0xFF && bytes[1] == 0xFE;
    if (little || (bytes[0] == 0xFE && bytes[1] == 0xFF)) {
      return String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2)
          little ? bytes[i] | bytes[i + 1] << 8 : bytes[i] << 8 | bytes[i + 1],
      ]);
    }
  }
  try {
    final text = utf8.decode(bytes);
    return text.startsWith('\uFEFF') ? text.substring(1) : text;
  } on FormatException {
    return String.fromCharCodes([
      for (final byte in bytes)
        byte < 0x80
            ? byte
            : byte < 0xC0
            ? _cp1251.codeUnitAt(byte - 0x80)
            : byte - 0xC0 + 0x410,
    ]);
  }
}
