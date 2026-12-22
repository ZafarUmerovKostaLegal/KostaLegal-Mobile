abstract interface class SessionTokenAccess {
  Future<String?> readAccessToken();

  Future<void> deleteAccessToken();
}
