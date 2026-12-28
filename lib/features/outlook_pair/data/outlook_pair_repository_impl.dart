import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';
import '../domain/outlook_pair.dart';

const _base = '/api/v1/auth/outlook/pair';

class OutlookPairRepositoryImpl implements OutlookPairRepository {
  const OutlookPairRepositoryImpl(this._api);

  final ApiClient _api;

  Map<Object?, Object?>? _body(http.Response response) {
    if (response.statusCode == 404) return null;
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    return body is Map ? body : const {};
  }

  @override
  Future<PairRequest?> request(String code) async {
    final body = _body(
      await _api.get(
        '$_base/info',
        queryParameters: {'code': code},
        allowErrorStatuses: const {404},
      ),
    );
    return body == null
        ? null
        : PairRequest(
            device: pairDeviceLabel('${body['device'] ?? ''}'),
            address: '${body['requesterIp'] ?? ''}',
            sameNetwork: body['sameNetwork'] == true,
          );
  }

  @override
  Future<String?> confirm(String code) async {
    final body = _body(
      await _api.post(
        '$_base/confirm',
        body: {'code': code},
        allowErrorStatuses: const {404},
      ),
    );
    return body == null ? null : '${body['number'] ?? ''}'.trim();
  }

  @override
  Future<void> deny(String code) =>
      _api.post('$_base/deny', body: {'code': code});
}
