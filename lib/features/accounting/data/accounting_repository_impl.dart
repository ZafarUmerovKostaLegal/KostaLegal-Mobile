import 'dart:convert';

import '../../../core/network/api_client.dart';
import '../domain/accounting_repository.dart';
import '../domain/invoice_registry.dart';

const _base = '/api/v1/time-tracking/invoice-registry';

class AccountingRepositoryImpl implements AccountingRepository {
  AccountingRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Map<String, dynamic> _map(String body) {
    if (body.trim().isEmpty) return const {};
    final v = jsonDecode(body);
    return v is Map<String, dynamic> ? v : const {};
  }

  @override
  Future<List<RegistryYear>> registryYears() async {
    final res = await _api.get('$_base/years');
    return decodeRegistryYears(_map(res.body));
  }

  @override
  Future<RegistrySheet> registrySheet(String year) async {
    final res = await _api.get('$_base/${Uri.encodeComponent(year)}');
    return decodeRegistrySheet(year, _map(res.body));
  }

  @override
  Future<void> createRow(RegistryRow row) =>
      _api.post('$_base/2026/rows', body: row);

  @override
  Future<void> patchRow(String id, RegistryRow changes) =>
      _api.patch('$_base/2026/rows/${Uri.encodeComponent(id)}', body: changes);

  @override
  Future<void> saveClientName(List<String> invoiceIds, String name) => _api.put(
    '$_base/$registrySystemYear/client-name',
    body: {'invoiceIds': invoiceIds, 'name': name},
  );
}

List<RegistryYear> decodeRegistryYears(Map<String, dynamic> json) {
  final raw = json['years'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if (item is Map && item['id'] is String)
        RegistryYear(
          id: item['id'] as String,
          sheetName:
              '${item['sheetName'] ?? registrySheetName(item['id'] as String)}',
          mode: registrySheetModeOf(item['mode'] as String?),
          rowCount: (item['rowCount'] as num?)?.toInt() ?? 0,
        ),
  ];
}

RegistrySheet decodeRegistrySheet(String year, Map<String, dynamic> json) {
  final raw = json['rows'];
  final rows = <RegistryRow>[];
  if (raw is List) {
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is! Map) continue;
      final row = <String, String>{};
      item.forEach((k, v) {
        row['$k'] = v == null ? '' : '$v';
      });
      if ((row['id'] ?? '').trim().isEmpty) row['id'] = 'row-${i + 1}';
      rows.add(normalizeRegistryRow(row, system: year == registrySystemYear));
    }
  }
  return RegistrySheet(
    year: '${json['year'] ?? year}',
    sheetName: '${json['sheetName'] ?? registrySheetName(year)}',
    mode: registrySheetModeOf(json['mode'] as String?),
    rows: rows,
  );
}
