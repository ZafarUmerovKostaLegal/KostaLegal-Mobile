import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../error/exceptions.dart';
import 'api_http_client_stub.dart'
    if (dart.library.io) 'api_http_client_io.dart';
import 'session_token_access.dart';
import 'transport_guard.dart';

typedef ApiFile = ({String field, String path, String name});

typedef ApiContent = ({
  String field,
  String name,
  String type,
  Uint8List bytes,
});

class ApiClient {
  ApiClient({
    required SessionTokenAccess sessionTokens,
    http.Client? httpClient,
    String Function()? gatewayBase,
  }) : _sessionTokens = sessionTokens,
       _gatewayBase = gatewayBase ?? _configuredGateway,
       _httpClient = httpClient ?? createApiHttpClient();

  static const Duration _requestTimeout = Duration(seconds: 15);

  final SessionTokenAccess _sessionTokens;
  final String Function() _gatewayBase;
  final http.Client _httpClient;
  final Map<String, Future<http.Response>> _inFlightGets = {};
  final _sessionExpired = StreamController<void>.broadcast();

  Stream<void> get sessionExpired => _sessionExpired.stream;

  static String _configuredGateway() => ApiConfig.gatewayBase;

  void close() {
    _inFlightGets.clear();
    _httpClient.close();
    unawaited(_sessionExpired.close());
  }

  Future<http.Response> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
    Duration? timeout,
  }) {
    return _request(
      method: 'GET',
      path: path,
      queryParameters: queryParameters,
      allowErrorStatuses: allowErrorStatuses,
      timeout: timeout,
    );
  }

  Future<http.Response> getBinary(
    String path, {
    Duration timeout = const Duration(seconds: 60),
  }) {
    return _request(method: 'GET', path: path, accept: '*/*', timeout: timeout);
  }

  Future<http.Response> post(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
    Set<int> allowErrorStatuses = const {},
  }) {
    return _request(
      method: 'POST',
      path: path,
      body: body,
      requiresAuth: requiresAuth,
      allowErrorStatuses: allowErrorStatuses,
    );
  }

  Future<http.Response> put(String path, {Map<String, dynamic>? body}) {
    return _request(method: 'PUT', path: path, body: body);
  }

  Future<http.Response> patch(String path, {Map<String, dynamic>? body}) {
    return _request(method: 'PATCH', path: path, body: body);
  }

  Future<http.Response> delete(String path, {Map<String, dynamic>? body}) {
    return _request(method: 'DELETE', path: path, body: body);
  }

  Future<http.Response> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 60),
    Set<int> allowErrorStatuses = const {},
    Map<String, String> headers = const {},
  }) {
    return _request(
      method: method.toUpperCase(),
      path: path,
      body: body,
      extraHeaders: headers,
      timeout: timeout,
      allowErrorStatuses: allowErrorStatuses,
    );
  }

  Uri resolve(String path) => Uri.parse(_gatewayBase()).resolve(path);

  Future<http.Response> putBytes(
    String path,
    List<int> bytes, {
    Duration timeout = const Duration(minutes: 5),
    Set<int> allowErrorStatuses = const {},
  }) async {
    final token = await _requireAccessToken();
    final response = await guardTransport(
      () => _httpClient
          .put(
            Uri.parse('${_gatewayBase()}$path'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/octet-stream',
            },
            body: bytes,
          )
          .timeout(timeout),
    );
    return _validateResponse(
      response,
      token: token,
      allowErrorStatuses: allowErrorStatuses,
    );
  }

  Future<http.Response> multipart(
    String method,
    String path, {
    required Map<String, String> fields,
    String? fileField,
    String? filePath,
    String? fileName,
    List<ApiFile> files = const [],
    List<ApiContent> contents = const [],
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final token = await _requireAccessToken();
    final uri = Uri.parse('${_gatewayBase()}$path');
    final request = http.MultipartRequest(method.toUpperCase(), uri);
    request.headers['Accept'] = 'application/json';
    request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll(fields);

    if (fileField != null && filePath != null && filePath.isNotEmpty) {
      request.files.add(
        await guardTransport(
          () => http.MultipartFile.fromPath(
            fileField,
            filePath,
            filename: fileName,
          ),
        ),
      );
    }

    for (final file in files) {
      request.files.add(
        await guardTransport(
          () => http.MultipartFile.fromPath(
            file.field,
            file.path,
            filename: file.name,
          ),
        ),
      );
    }

    for (final content in contents) {
      request.files.add(
        http.MultipartFile.fromBytes(
          content.field,
          content.bytes,
          filename: content.name,
          contentType: MediaType.parse(content.type),
        ),
      );
    }

    _inFlightGets.clear();
    final response = await guardTransport(
      () => _httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout),
    );
    return _validateResponse(response, token: token);
  }

  Future<http.Response> _request({
    required String method,
    required String path,
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool requiresAuth = true,
    Set<int> allowErrorStatuses = const {},
    String accept = 'application/json',
    Map<String, String> extraHeaders = const {},
    Duration? timeout,
  }) async {
    final headers = <String, String>{'Accept': accept, ...extraHeaders};
    String? token;

    if (requiresAuth) {
      token = await _requireAccessToken();
      headers['Authorization'] = 'Bearer $token';
    }

    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }

    final uri = Uri.parse('${_gatewayBase()}$path').replace(
      queryParameters: queryParameters == null || queryParameters.isEmpty
          ? null
          : queryParameters,
    );
    final encodedBody = body == null ? null : jsonEncode(body);
    final requestTimeout = timeout ?? _requestTimeout;

    if (method != 'GET') {
      _inFlightGets.clear();
    }

    final response = await guardTransport(
      () => switch (method) {
        'GET' => _sendGet(
          uri: uri,
          headers: headers,
          cacheKey: '${token ?? ''}|$accept|${extraHeaders.values.join()}|$uri',
          timeout: requestTimeout,
        ),
        'POST' =>
          _httpClient
              .post(uri, headers: headers, body: encodedBody)
              .timeout(requestTimeout),
        'PUT' =>
          _httpClient
              .put(uri, headers: headers, body: encodedBody)
              .timeout(requestTimeout),
        'PATCH' =>
          _httpClient
              .patch(uri, headers: headers, body: encodedBody)
              .timeout(requestTimeout),
        'DELETE' =>
          _httpClient
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(requestTimeout),
        _ => throw UnsupportedError('Unsupported HTTP method: $method'),
      },
    );

    return _validateResponse(
      response,
      token: token,
      allowErrorStatuses: allowErrorStatuses,
    );
  }

  Future<http.Response> _sendGet({
    required Uri uri,
    required Map<String, String> headers,
    required String cacheKey,
    required Duration timeout,
  }) {
    final existing = _inFlightGets[cacheKey];
    if (existing != null) {
      return existing.timeout(timeout);
    }
    late final Future<http.Response> future;
    future = _httpClient
        .get(uri, headers: headers)
        .timeout(timeout)
        .whenComplete(() {
          if (identical(_inFlightGets[cacheKey], future)) {
            _inFlightGets.remove(cacheKey);
          }
        });
    _inFlightGets[cacheKey] = future;
    return future;
  }

  Future<String> _requireAccessToken() async {
    final token = await _sessionTokens.readAccessToken();
    if (token == null || token.isEmpty) {
      throw const AuthException('Пользователь не авторизован');
    }
    return token;
  }

  Future<void> _expireSession(String? token) async {
    if (token == null) return;
    try {
      if (await _sessionTokens.readAccessToken() != token) return;
      await _sessionTokens.deleteAccessToken();
    } catch (_) {}
    if (!_sessionExpired.isClosed) _sessionExpired.add(null);
  }

  Future<http.Response> _validateResponse(
    http.Response response, {
    required String? token,
    Set<int> allowErrorStatuses = const {},
  }) async {
    if (response.statusCode == 401) {
      await _expireSession(token);
      throw const AuthException('Сессия истекла. Войдите снова.');
    }

    if (allowErrorStatuses.contains(response.statusCode)) {
      return response;
    }

    if (response.statusCode >= 400) {
      throw ServerException(_formatErrorBody(response), response.statusCode);
    }

    return response;
  }

  static String _formatErrorBody(http.Response response) {
    final status = response.statusCode;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final detail = decoded['detail'] ?? decoded['message'];
        if (detail is String && detail.trim().isNotEmpty) {
          final text = detail.trim();
          if (text.toLowerCase().contains('kosta daily') &&
              text.toLowerCase().contains('unavailable')) {
            return 'Kosta Daily недоступна. Проверьте сервис чата и повторите.';
          }
          return text;
        }
      }
    } catch (_) {}
    if (status >= 500) return 'Ошибка сервера: $status';
    return 'Ошибка запроса: $status';
  }
}
