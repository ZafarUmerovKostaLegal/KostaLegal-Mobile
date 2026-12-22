import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

http.Client createApiHttpClient() {
  final inner = HttpClient()
    ..autoUncompress = true
    ..connectionTimeout = const Duration(seconds: 10)
    ..idleTimeout = const Duration(seconds: 60);
  return IOClient(inner);
}
