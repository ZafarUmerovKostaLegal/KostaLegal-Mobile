import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

abstract final class ApiConfig {
  static String get gatewayBase => _env(
    'GATEWAY_BASE_URL',
    const String.fromEnvironment(
      'GATEWAY_BASE_URL',
      defaultValue: 'https://ticketsback.kostalegal.com',
    ),
  );

  static String get azureTenantId =>
      _env('AZURE_TENANT_ID', const String.fromEnvironment('AZURE_TENANT_ID'));

  static String get azureClientId =>
      _env('AZURE_CLIENT_ID', const String.fromEnvironment('AZURE_CLIENT_ID'));

  static String get redirectUri => defaultTargetPlatform == TargetPlatform.iOS
      ? _env(
          'AUTH_REDIRECT_URI_IOS',
          const String.fromEnvironment(
            'AUTH_REDIRECT_URI_IOS',
            defaultValue: 'msauth.com.kostalegal.tickets://auth/callback',
          ),
        )
      : _androidRedirectUri;

  static String get _androidRedirectUri => _env(
    'AUTH_REDIRECT_URI',
    const String.fromEnvironment(
      'AUTH_REDIRECT_URI',
      defaultValue:
          'msauth://com.kostalegal.tickets/QWv/YpjNHWz0oXRS6wMEogdvvn0=',
    ),
  );

  static const azureScopes = ['openid', 'profile', 'email', 'User.Read'];

  static String get azureAuthorityBase =>
      'https://login.microsoftonline.com/$azureTenantId';

  static String get discoveryUrl =>
      '$azureAuthorityBase/v2.0/.well-known/openid-configuration';

  static String get azureAuthorizationEndpoint =>
      '$azureAuthorityBase/oauth2/v2.0/authorize';

  static String get azureTokenEndpoint =>
      '$azureAuthorityBase/oauth2/v2.0/token';

  static String get exchangeUrl => '$gatewayBase/api/v1/auth/azure/exchange';

  static String get currentUserUrl => '$gatewayBase/api/v1/users/me';

  static String get logoutUrl =>
      '$gatewayBase/api/v1/auth/azure/session/logout';

  static bool get isAzureConfigured =>
      azureTenantId.isNotEmpty && azureClientId.isNotEmpty;

  static String _env(String key, String fallback) {
    final fromFile = dotenv.isInitialized ? dotenv.env[key] : null;
    if (fromFile != null && fromFile.isNotEmpty) {
      return fromFile;
    }

    return fallback;
  }
}
