import 'package:equatable/equatable.dart';

class PairRequest extends Equatable {
  const PairRequest({
    this.device = '',
    this.address = '',
    this.sameNetwork = false,
  });

  final String device;
  final String address;
  final bool sameNetwork;

  @override
  List<Object?> get props => [device, address, sameNetwork];
}

abstract class OutlookPairRepository {
  Future<PairRequest?> request(String code);

  Future<String?> confirm(String code);

  Future<void> deny(String code);
}

String cleanPairCode(String raw) {
  final value = raw.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  final code = value.length > 8 ? value.substring(0, 8) : value;
  return code.length > 4
      ? '${code.substring(0, 4)}-${code.substring(4)}'
      : code;
}

bool isPairCodeReady(String code) => code.replaceAll('-', '').length == 8;

const _systems = {
  'iPhone|iPad|iOS': 'iOS',
  'Android': 'Android',
  'Mac OS X|Macintosh': 'macOS',
  'Windows': 'Windows',
};

const _apps = {
  'Outlook': 'Outlook',
  'Edg/': 'Edge',
  'Chrome/': 'Chrome',
  'Safari/': 'Safari',
};

String pairDeviceLabel(String userAgent) {
  String? find(Map<String, String> names) => names.entries
      .where(
        (entry) => RegExp(entry.key, caseSensitive: false).hasMatch(userAgent),
      )
      .firstOrNull
      ?.value;
  final label = [?find(_apps), ?find(_systems)].join(' · ');
  if (label.isNotEmpty) return label;
  final text = userAgent.trim();
  return text.length > 80 ? text.substring(0, 80) : text;
}
