import 'dart:convert';

import '../../../../core/network/api_client.dart';
import '../../domain/entities/tt_firm_bank.dart';
import '../../domain/repositories/tt_firm_banks_repository.dart';

class TtFirmBanksGateway implements TtFirmBanksRepository {
  const TtFirmBanksGateway(this._api);

  static const _base = '/api/v1/time-tracking/firm-bank-profiles';

  final ApiClient _api;

  static String _one(String id) => '$_base/${Uri.encodeComponent(id)}';

  @override
  Future<List<FirmBank>> list() async {
    final response = await _api.get(_base);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final items = decoded is Map ? decoded['items'] : null;
    return [
      if (items is List)
        for (final item in items)
          if (item is Map && '${item['id'] ?? ''}'.isNotEmpty) _parse(item),
    ];
  }

  static FirmBank _parse(Map<Object?, Object?> item) {
    final currency = '${item['accountCurrency'] ?? ''}'.trim().toUpperCase();
    return FirmBank(
      id: '${item['id']}',
      isDefault: item['isDefault'] == true,
      currency: currency.isEmpty ? 'EUR' : currency,
      values: {
        for (final field in FirmBankField.values)
          if ('${item[field.name] ?? ''}'.trim() case final text
              when text.isNotEmpty)
            field: text,
      },
    );
  }

  @override
  Future<void> save(FirmBank bank) async {
    final body = <String, Object?>{
      for (final field in FirmBankField.values) field.name: bank[field].trim(),
      'accountCurrency': bank.currency,
      if (bank.isDefault) 'isDefault': true,
    };
    if (bank.id.isEmpty) {
      await _api.send('POST', _base, body: body);
    } else {
      await _api.patch(_one(bank.id), body: body);
    }
  }

  @override
  Future<void> setDefault(String id) => _api.post('${_one(id)}/set-default');

  @override
  Future<void> delete(String id) => _api.delete(_one(id));
}
