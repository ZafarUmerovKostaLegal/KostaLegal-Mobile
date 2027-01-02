import '../entities/chat_encryption.dart';

typedef DeviceNumberCheck = Future<bool> Function(String typed);

abstract interface class ChatEncryptionRepository {
  Stream<void> get changes;
  Future<ChatEncryptionStatus> status();

  Future<ChatRoomEncryption> room(int roomId);
  Future<void> turnOn(int roomId);

  Future<CompanyKeyDraft> draftCompanyKey();
  Future<void> confirmCompanyKey(CompanyKeyDraft draft, String fileText);
  Future<List<int>> usersWithKeys();
  Future<String> reissueCode(int userId, String companyFile);
  Future<List<int>> usersWithoutServerKey();
  Future<List<int>> keepKeysWithCompanyFile(
    List<int> userIds,
    String companyFile,
  );

  Future<void> createIdentity();
  Future<void> checkServerKey();
  Future<RecoveryCodeDraft> draftRecoveryCode();
  Future<void> unlockWithCode(String code);
  Future<void> forgetThisDevice();

  Future<void> requestKeyFromDevice(
    void Function(String digits) onNumber,
    DeviceCancel cancel,
  );
  Stream<void> get deviceSignals;
  Future<ChatDeviceRequest?> waitingDevice();
  Future<DeviceNumberCheck> acceptDevice(int id, DeviceCancel cancel);
  Future<void> declineDevice(int id);
}
