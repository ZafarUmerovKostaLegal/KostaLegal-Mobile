import 'dart:io';

import '../error/exceptions.dart';

Exception? platformTransportError(Object error) => switch (error) {
  FileSystemException() => const ServerException(
    'Не удалось прочитать файл. Выберите его ещё раз.',
  ),
  TlsException() => const NetworkException(
    'Не удалось установить защищённое соединение с сервером',
  ),
  IOException() => const NetworkException(),
  _ => null,
};
