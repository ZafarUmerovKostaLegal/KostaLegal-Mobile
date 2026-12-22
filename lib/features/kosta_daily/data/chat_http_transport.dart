import 'dart:typed_data';

import '../../../core/network/api_client.dart';

abstract interface class ChatHttpTransport {
  Future<ChatHttpResponse> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
  });
  Future<ChatHttpResponse> post(String path, Map<String, dynamic> body);
  Future<ChatHttpResponse> put(String path, Map<String, dynamic> body);
  Future<ChatHttpResponse> patch(String path, Map<String, dynamic> body);
  Future<ChatHttpResponse> delete(String path, {Map<String, dynamic>? body});
  Future<ChatHttpResponse> upload(
    String path, {
    required Map<String, String> fields,
    required String filePath,
    String? fileName,
  });
  Future<Uint8List> download(String path);
}

class ChatHttpResponse {
  const ChatHttpResponse(this.body, {required this.statusCode});

  final String body;
  final int statusCode;
}

class ApiClientChatTransport implements ChatHttpTransport {
  ApiClientChatTransport(this._api);

  final ApiClient _api;

  @override
  Future<ChatHttpResponse> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
  }) async {
    final response = await _api.get(
      path,
      queryParameters: queryParameters,
      allowErrorStatuses: allowErrorStatuses,
    );
    return ChatHttpResponse(response.body, statusCode: response.statusCode);
  }

  @override
  Future<ChatHttpResponse> post(String path, Map<String, dynamic> body) async {
    final response = await _api.post(path, body: body);
    return ChatHttpResponse(response.body, statusCode: response.statusCode);
  }

  @override
  Future<ChatHttpResponse> put(String path, Map<String, dynamic> body) async {
    final response = await _api.put(path, body: body);
    return ChatHttpResponse(response.body, statusCode: response.statusCode);
  }

  @override
  Future<ChatHttpResponse> patch(String path, Map<String, dynamic> body) async {
    final response = await _api.patch(path, body: body);
    return ChatHttpResponse(response.body, statusCode: response.statusCode);
  }

  @override
  Future<ChatHttpResponse> delete(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final response = await _api.delete(path, body: body);
    return ChatHttpResponse(response.body, statusCode: response.statusCode);
  }

  @override
  Future<ChatHttpResponse> upload(
    String path, {
    required Map<String, String> fields,
    required String filePath,
    String? fileName,
  }) async {
    final response = await _api.multipart(
      'POST',
      path,
      fields: fields,
      fileField: 'file',
      filePath: filePath,
      fileName: fileName,
    );
    return ChatHttpResponse(response.body, statusCode: response.statusCode);
  }

  @override
  Future<Uint8List> download(String path) async {
    final response = await _api.getBinary(path);
    return response.bodyBytes;
  }
}
