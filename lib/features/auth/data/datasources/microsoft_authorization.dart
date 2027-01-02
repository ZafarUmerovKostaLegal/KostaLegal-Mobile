import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/error/exceptions.dart';

class AzureAuthCodeResult {
  const AzureAuthCodeResult({
    required this.code,
    required this.redirectUri,
    this.codeVerifier,
  });

  final String code;
  final String redirectUri;
  final String? codeVerifier;
}

abstract interface class MicrosoftAuthorization {
  Future<AzureAuthCodeResult> obtainAuthorizationCode();
}

class NativeMicrosoftAuthorization implements MicrosoftAuthorization {
  const NativeMicrosoftAuthorization({
    FlutterAppAuth appAuth = const FlutterAppAuth(),
  }) : _appAuth = appAuth;

  final FlutterAppAuth _appAuth;

  @override
  Future<AzureAuthCodeResult> obtainAuthorizationCode() async {
    if (!ApiConfig.isAzureConfigured) {
      throw const AuthException(
        'Не заданы AZURE_TENANT_ID и AZURE_CLIENT_ID в .env',
      );
    }

    final redirectUri = ApiConfig.redirectUri;
    try {
      final result = await _appAuth.authorize(
        AuthorizationRequest(
          ApiConfig.azureClientId,
          redirectUri,
          serviceConfiguration: AuthorizationServiceConfiguration(
            authorizationEndpoint: ApiConfig.azureAuthorizationEndpoint,
            tokenEndpoint: ApiConfig.azureTokenEndpoint,
          ),
          scopes: ApiConfig.azureScopes,
          promptValues: const [Prompt.selectAccount],
        ),
      );

      final code = result.authorizationCode;
      if (code == null || code.isEmpty) {
        throw const AuthException('Авторизация отменена');
      }

      return AzureAuthCodeResult(
        code: code,
        redirectUri: redirectUri,
        codeVerifier: result.codeVerifier,
      );
    } on FlutterAppAuthUserCancelledException {
      throw const AuthException('Вход отменён');
    } on PlatformException catch (e) {
      if (e.code == 'null_intent' ||
          (e.message?.toLowerCase().contains('null intent') ?? false)) {
        throw const AuthException(
          'Не удалось вернуть результат входа (Null intent). Попробуйте ещё '
          'раз или переустановите приложение.',
        );
      }
      throw AuthException(e.message ?? 'Ошибка входа через Microsoft');
    } on MissingPluginException {
      throw const AuthException('Вход через Microsoft недоступен');
    }
  }
}
