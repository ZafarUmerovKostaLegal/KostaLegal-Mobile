import 'package:equatable/equatable.dart';

const monitorPorts = ['HDMI', 'DisplayPort', 'USB-C', 'VGA', 'DVI'];
const monitorPanels = ['IPS', 'VA', 'TN', 'OLED', 'Mini-LED'];
const monitorResolutions = ['1920×1080', '2560×1440', '3440×1440', '3840×2160'];

const _blockStart = '--- монитор ---';
const _blockEnd = '---';

final _monitor = RegExp('монитор', caseSensitive: false);
final _line = RegExp(r'^\s*([^:：]+)[:：]\s*(.+)\s*$');
final _quotes = RegExp('["”″]');
final _inches = RegExp(r'\s*дюйм.*', caseSensitive: false);
final _hertz = RegExp(r'\s*гц|\s*hz', caseSensitive: false);
final _x = RegExp('x', caseSensitive: false);
final _looseNotes = RegExp(r'\n---\s*\n([\s\S]*)$');

bool isMonitorCategory(String? name) => _monitor.hasMatch(name ?? '');

class MonitorSpecs extends Equatable {
  const MonitorSpecs({
    this.diagonal = '',
    this.resolution = '',
    this.refresh = '',
    this.panel = '',
    this.ports = const [],
    this.vesa,
    this.curved,
  });

  final String diagonal;
  final String resolution;
  final String refresh;
  final String panel;
  final List<String> ports;
  final bool? vesa;
  final bool? curved;

  bool get isEmpty =>
      diagonal.trim().isEmpty &&
      resolution.trim().isEmpty &&
      refresh.trim().isEmpty &&
      panel.isEmpty &&
      ports.isEmpty &&
      vesa == null &&
      curved == null;

  List<String> get summary => [
    if (diagonal.trim().isNotEmpty) '${diagonal.trim()}"',
    if (resolution.trim().isNotEmpty) resolution.trim(),
    if (refresh.trim().isNotEmpty) '${refresh.trim()} Гц',
    if (panel.isNotEmpty) panel,
    if (ports.isNotEmpty) ports.join(', '),
    if (vesa == true) 'VESA',
    if (curved == true) 'изогнутый',
  ];

  @override
  List<Object?> get props => [
    diagonal,
    resolution,
    refresh,
    panel,
    ports,
    vesa,
    curved,
  ];
}

class MonitorDescription extends Equatable {
  const MonitorDescription({
    this.specs = const MonitorSpecs(),
    this.notes = '',
    this.hasBlock = false,
  });

  final MonitorSpecs specs;
  final String notes;
  final bool hasBlock;

  @override
  List<Object?> get props => [specs, notes, hasBlock];
}

bool? _yesNo(String raw) => switch (raw.trim().toLowerCase()) {
  'да' || 'yes' || 'true' || '1' => true,
  'нет' || 'no' || 'false' || '0' => false,
  _ => null,
};

List<String> _parsePorts(String raw) => [
  for (final part in raw.split(RegExp(r'[,;/|]+')))
    if (part.trim().isNotEmpty) _port(part.trim()),
];

String _port(String raw) {
  final v = raw.toLowerCase();
  if (v == 'dp' || v.contains('display')) return 'DisplayPort';
  if (v.contains('hdmi')) return 'HDMI';
  if (v.contains('usb')) return 'USB-C';
  if (v.contains('vga')) return 'VGA';
  if (v.contains('dvi')) return 'DVI';
  return raw;
}

String _panel(String raw) {
  final v = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '-');
  if (const {'IPS', 'VA', 'TN', 'OLED'}.contains(v)) return v;
  return v == 'MINI-LED' || v == 'MINILED' ? 'Mini-LED' : '';
}

enum _Field { diagonal, resolution, refresh, panel, ports, vesa, curved }

final _looseKeys = {
  _Field.diagonal: RegExp('диагонал|diagonal|inch|дюйм'),
  _Field.resolution: RegExp('разреш|resolution'),
  _Field.refresh: RegExp('частот|refresh|гц|hz'),
  _Field.panel: RegExp('панел|panel'),
  _Field.ports: RegExp('разъём|разъем|порт|port|connect'),
  _Field.vesa: RegExp('vesa'),
  _Field.curved: RegExp('изогнут|curved'),
};

final _blockKeys = {
  _Field.diagonal: RegExp('^диагонал'),
  _Field.resolution: RegExp('^разреш'),
  _Field.refresh: RegExp('^частот'),
  _Field.panel: RegExp('^панел'),
  _Field.ports: RegExp('^(разъём|разъем|порт)'),
  _Field.vesa: RegExp(r'^vesa$'),
  _Field.curved: RegExp('^изогнут'),
};

MonitorSpecs? _parseLines(String text, Map<_Field, RegExp> keys) {
  final found = <_Field, String>{};
  for (final line in text.split('\n')) {
    final m = _line.firstMatch(line);
    if (m == null) continue;
    final key = m[1]!.trim().toLowerCase();
    for (final entry in keys.entries) {
      if (!entry.value.hasMatch(key)) continue;
      found[entry.key] = m[2]!.trim();
      break;
    }
  }
  if (found.isEmpty) return null;
  return MonitorSpecs(
    diagonal: (found[_Field.diagonal] ?? '')
        .replaceAll(_quotes, '')
        .replaceFirst(_inches, '')
        .trim(),
    resolution: (found[_Field.resolution] ?? '').replaceAll(_x, '×'),
    refresh: (found[_Field.refresh] ?? '').replaceAll(_hertz, '').trim(),
    panel: _panel(found[_Field.panel] ?? ''),
    ports: _parsePorts(found[_Field.ports] ?? ''),
    vesa: _yesNo(found[_Field.vesa] ?? ''),
    curved: _yesNo(found[_Field.curved] ?? ''),
  );
}

MonitorDescription parseMonitorDescription(String? description) {
  final text = (description ?? '').replaceAll('\r\n', '\n').trim();
  if (text.isEmpty) return const MonitorDescription();

  final start = text.toLowerCase().indexOf(_blockStart);
  if (start < 0) {
    final specs = _parseLines(text, _looseKeys);
    if (specs == null) return MonitorDescription(notes: text);
    return MonitorDescription(
      specs: specs,
      notes: _looseNotes.firstMatch(text)?[1]?.trim() ?? '',
      hasBlock: true,
    );
  }

  final after = text
      .substring(start + _blockStart.length)
      .replaceFirst(RegExp(r'^\n+'), '');
  final end = after.startsWith(_blockEnd) ? 0 : after.indexOf('\n$_blockEnd');
  final block = end >= 0 ? after.substring(0, end) : after;
  final notes = end >= 0
      ? after.substring(end).replaceFirst(RegExp('^\n?$_blockEnd'), '').trim()
      : text.substring(0, start).trim();
  return MonitorDescription(
    specs: _parseLines(block, _blockKeys) ?? const MonitorSpecs(),
    notes: notes,
    hasBlock: true,
  );
}

String formatMonitorDescription(MonitorSpecs specs, String notes) {
  final block = [
    _blockStart,
    if (specs.diagonal.trim().isNotEmpty)
      'Диагональ: ${specs.diagonal.trim().replaceAll(_quotes, '')}"',
    if (specs.resolution.trim().isNotEmpty)
      'Разрешение: ${specs.resolution.trim().replaceAll(_x, '×')}',
    if (specs.refresh.trim().isNotEmpty) 'Частота: ${specs.refresh.trim()} Гц',
    if (specs.panel.isNotEmpty) 'Панель: ${specs.panel}',
    if (specs.ports.isNotEmpty) 'Разъёмы: ${specs.ports.join(', ')}',
    if (specs.vesa != null) 'VESA: ${specs.vesa! ? 'да' : 'нет'}',
    if (specs.curved != null) 'Изогнутый: ${specs.curved! ? 'да' : 'нет'}',
    _blockEnd,
  ].join('\n');
  final free = notes.trim();
  return free.isEmpty ? block : '$block\n$free';
}
