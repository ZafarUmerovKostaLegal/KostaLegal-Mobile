import 'dart:async';

import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_encryption.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_encryption_repository.dart';

class FakeEncryption implements ChatEncryptionRepository {
  final _changes = StreamController<void>.broadcast();
  final signals = StreamController<void>.broadcast();
  final calls = <String>[];
  ChatEncryptionStatus current = const ChatEncryptionStatus();
  ChatRoomEncryption roomState = const ChatRoomEncryption(
    supported: true,
    active: false,
    members: [
      ChatKeyHolder(userId: 1, fingerprint: '11111 22222'),
      ChatKeyHolder(userId: 2),
    ],
  );
  Object? failure;
  List<int> withoutServerKey = [];
  List<int> notKept = [];
  ChatDeviceRequest? request;
  Completer<DeviceNumberCheck> acceptance = Completer();
  Completer<void> handover = Completer();
  void Function(String)? showNumber;

  void set(ChatEncryptionStatus status) {
    current = status;
    _changes.add(null);
  }

  Future<void> _call(String name) async {
    calls.add(name);
    final error = failure;
    if (error != null) throw error;
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Stream<void> get deviceSignals => signals.stream;

  @override
  Future<ChatEncryptionStatus> status() async => current;

  @override
  Future<ChatRoomEncryption> room(int roomId) async => roomState;

  @override
  Future<void> turnOn(int roomId) async {
    await _call('on:$roomId');
    roomState = ChatRoomEncryption(
      supported: true,
      active: true,
      members: roomState.members,
    );
  }

  @override
  Future<CompanyKeyDraft> draftCompanyKey() async =>
      const CompanyKeyDraft(publicKey: 'p', fileText: 'KEY:p');

  @override
  Future<void> confirmCompanyKey(CompanyKeyDraft draft, String fileText) =>
      _call('company:$fileText');

  @override
  Future<List<int>> usersWithKeys() async => [1, 2];

  @override
  Future<String> reissueCode(int userId, String companyFile) async {
    await _call('reissue:$userId:$companyFile');
    return 'AAAAA-BBBBB-CCCCC-DDDDD-EEEEE';
  }

  @override
  Future<List<int>> usersWithoutServerKey() async => withoutServerKey;

  @override
  Future<List<int>> keepKeysWithCompanyFile(
    List<int> userIds,
    String companyFile,
  ) async {
    await _call('keep:${userIds.join(',')}:$companyFile');
    return withoutServerKey = notKept;
  }

  @override
  Future<void> createIdentity() => _call('identity');

  @override
  Future<void> checkServerKey() => _call('check');

  @override
  Future<RecoveryCodeDraft> draftRecoveryCode() async => RecoveryCodeDraft(
    code: '11111-22222-33333-44444-55555',
    save: () => _call('save'),
  );

  @override
  Future<void> unlockWithCode(String code) => _call('unlock:$code');

  @override
  Future<void> forgetThisDevice() => _call('forget');

  @override
  Future<void> requestKeyFromDevice(
    void Function(String digits) onNumber,
    DeviceCancel cancel,
  ) {
    calls.add('request');
    showNumber = onNumber;
    return (handover = Completer()).future;
  }

  @override
  Future<ChatDeviceRequest?> waitingDevice() async => request;

  @override
  Future<DeviceNumberCheck> acceptDevice(int id, DeviceCancel cancel) {
    calls.add('accept:$id');
    return acceptance.future;
  }

  @override
  Future<void> declineDevice(int id) async {
    calls.add('decline:$id');
    request = null;
  }
}
