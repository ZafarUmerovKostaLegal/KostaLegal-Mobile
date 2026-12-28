class ServerException implements Exception {
  const ServerException([this.message = 'Ошибка сервера', this.statusCode]);

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthException implements Exception {
  const AuthException([this.message = 'Ошибка авторизации']);

  final String message;

  @override
  String toString() => message;
}

class NetworkException implements Exception {
  const NetworkException([this.message = 'Нет подключения к сети']);

  final String message;

  @override
  String toString() => message;
}

String userErrorText(Object error) => switch (error) {
  ServerException(:final message) ||
  AuthException(:final message) ||
  NetworkException(:final message) => message,
  _ => 'Что-то пошло не так. Попробуйте ещё раз.',
};
