import 'dart:convert';

import '../chat_http_transport.dart';

class E2eApi {
  const E2eApi(this._transport);

  static const _base = '/api/v1/kosta-daily/e2e';

  final ChatHttpTransport _transport;

  Future<Map<String, dynamic>> get(String path) async =>
      _decode(await _transport.get('$_base$path'));

  Future<Map<String, dynamic>> post(
    String path, [
    Map<String, dynamic> body = const {},
  ]) async => _decode(await _transport.post('$_base$path', body));

  Map<String, dynamic> _decode(ChatHttpResponse response) {
    if (response.body.trim().isEmpty) return {};
    final raw = jsonDecode(response.body);
    return raw is Map ? Map<String, dynamic>.from(raw) : {};
  }
}

int e2eInt(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

String? e2eText(dynamic value) =>
    value is String && value.isNotEmpty ? value : null;

List<Map<String, dynamic>> e2eItems(dynamic value) => [
  if (value is List)
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
];
