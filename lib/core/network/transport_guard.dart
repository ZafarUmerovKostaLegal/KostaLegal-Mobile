import 'dart:async';

import 'package:http/http.dart' as http;

import '../error/exceptions.dart';
import 'transport_errors_stub.dart'
    if (dart.library.io) 'transport_errors_io.dart';

Future<T> guardTransport<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on TimeoutException {
    throw const NetworkException('Превышено время ожидания ответа сервера');
  } on http.ClientException {
    throw const NetworkException();
  } catch (error, stack) {
    final mapped = platformTransportError(error);
    if (mapped == null) rethrow;
    Error.throwWithStackTrace(mapped, stack);
  }
}
