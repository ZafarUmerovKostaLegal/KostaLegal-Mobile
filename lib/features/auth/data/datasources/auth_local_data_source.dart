import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/network/session_token_access.dart';

abstract interface class AuthLocalDataSource implements SessionTokenAccess {
  Future<void> writeAccessToken(String token);
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  AuthLocalDataSourceImpl({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _tokenKey = 'access_token';

  final FlutterSecureStorage _storage;
  String? _cachedToken;
  bool _loaded = false;
  Future<String?>? _pendingRead;

  @override
  Future<String?> readAccessToken() {
    if (_loaded) return Future<String?>.value(_cachedToken);
    final inFlight = _pendingRead;
    if (inFlight != null) return inFlight;
    late final Future<String?> future;
    future = _storage
        .read(key: _tokenKey)
        .then((value) {
          if (identical(_pendingRead, future)) {
            _cachedToken = value;
            _loaded = true;
            _pendingRead = null;
          }
          return _loaded ? _cachedToken : value;
        })
        .catchError((Object error, StackTrace stackTrace) {
          if (identical(_pendingRead, future)) {
            _pendingRead = null;
          }
          Error.throwWithStackTrace(error, stackTrace);
        });
    _pendingRead = future;
    return future;
  }

  @override
  Future<void> writeAccessToken(String token) async {
    _cachedToken = token;
    _loaded = true;
    _pendingRead = null;
    await _storage.write(key: _tokenKey, value: token);
  }

  @override
  Future<void> deleteAccessToken() async {
    _cachedToken = null;
    _loaded = true;
    _pendingRead = null;
    await _storage.delete(key: _tokenKey);
  }
}
