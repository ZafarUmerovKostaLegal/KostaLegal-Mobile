import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/config/api_config.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/transport_guard.dart';
import '../models/user_model.dart';
import 'microsoft_authorization.dart';

abstract interface class AuthRemoteDataSource {
  Future<String> exchangeCode(AzureAuthCodeResult authCode);

  Future<UserModel> fetchCurrentUser();

  Future<void> logoutSession();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  AuthRemoteDataSourceImpl({
    required ApiClient apiClient,
    http.Client? httpClient,
  }) : _apiClient = apiClient,
       _httpClient = httpClient ?? http.Client();

  final ApiClient _apiClient;
  final http.Client _httpClient;

  static const _exchangeTimeout = Duration(seconds: 15);

  @override
  Future<String> exchangeCode(AzureAuthCodeResult authCode) async {
    final body = <String, dynamic>{
      'code': authCode.code,
      'redirect_uri': authCode.redirectUri,
      'redirectUri': authCode.redirectUri,
    };
    if (authCode.codeVerifier != null && authCode.codeVerifier!.isNotEmpty) {
      body['code_verifier'] = authCode.codeVerifier;
      body['codeVerifier'] = authCode.codeVerifier;
    }

    final response = await guardTransport(
      () => _httpClient
          .post(
            Uri.parse(ApiConfig.exchangeUrl),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_exchangeTimeout),
    );

    if (response.statusCode >= 500) {
      throw ServerException(
        'Сервер авторизации временно недоступен (код ${response.statusCode}). '
        'Попробуйте позже.',
        response.statusCode,
      );
    }
    if (response.statusCode != 200) {
      throw AuthException(
        'Не удалось войти (код ${response.statusCode}). Попробуйте ещё раз '
        'или обратитесь в IT-службу.',
      );
    }

    final Object? data;
    try {
      data = jsonDecode(response.body);
    } on FormatException {
      throw const ServerException('Некорректный ответ сервера авторизации');
    }
    final token = data is Map<String, dynamic> ? data['access_token'] : null;
    if (token is! String || token.isEmpty) {
      throw const AuthException('Сервер не вернул access_token');
    }

    return token;
  }

  @override
  Future<UserModel> fetchCurrentUser() async {
    final response = await _apiClient.get('/api/v1/users/me');
    try {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return UserModel.fromJson(data);
    } catch (_) {
      throw const ServerException('Сервер вернул некорректный профиль');
    }
  }

  @override
  Future<void> logoutSession() async {
    await _apiClient.post('/api/v1/auth/azure/session/logout');
  }
}
