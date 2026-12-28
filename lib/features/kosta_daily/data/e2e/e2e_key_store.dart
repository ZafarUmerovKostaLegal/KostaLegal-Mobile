import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class E2eKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureE2eKeyStore implements E2eKeyStore {
  const SecureE2eKeyStore([this._storage = const FlutterSecureStorage()]);

  static const _prefix = 'kosta-daily-e2e:';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: '$_prefix$key');

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: '$_prefix$key', value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: '$_prefix$key');
}
