import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/config/api_config.dart';

void main() {
  test('uses the configured default when a value is missing', () {
    dotenv.testLoad(fileInput: 'GATEWAY_BASE_URL=');

    expect(
      ApiConfig.gatewayBase,
      const String.fromEnvironment(
        'GATEWAY_BASE_URL',
        defaultValue: 'https://ticketsback.kostalegal.com',
      ),
    );
  });

  test('the application asset takes precedence over build-time defaults', () {
    dotenv.testLoad(
      fileInput: '''
GATEWAY_BASE_URL=https://gateway.example.test
AZURE_TENANT_ID=tenant
AZURE_CLIENT_ID=client
AUTH_REDIRECT_URI=example://login
''',
    );

    expect(ApiConfig.isAzureConfigured, isTrue);
    expect(
      ApiConfig.exchangeUrl,
      'https://gateway.example.test/api/v1/auth/azure/exchange',
    );
    expect(
      ApiConfig.azureAuthorizationEndpoint,
      'https://login.microsoftonline.com/tenant/oauth2/v2.0/authorize',
    );
    expect(ApiConfig.redirectUri, 'example://login');
  });
}
