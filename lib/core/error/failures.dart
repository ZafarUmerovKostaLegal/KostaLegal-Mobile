import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Ошибка сервера']);
}

class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Ошибка авторизации']);
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Нет подключения к сети']);
}

class NotAuthenticatedFailure extends Failure {
  const NotAuthenticatedFailure() : super('');
}
