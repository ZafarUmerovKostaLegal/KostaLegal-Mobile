import 'package:equatable/equatable.dart';

import '../../../../core/error/exceptions.dart';

const recoveryCodeAlphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const recoveryCodeLength = 25;

String normalizeRecoveryCode(String value) => value
    .toUpperCase()
    .replaceAll('O', '0')
    .replaceAll(RegExp('[IL]'), '1')
    .replaceAll(RegExp('[^0-9A-Z]'), '');

String formatRecoveryCode(String value) => RegExp(
  '.{1,5}',
).allMatches(normalizeRecoveryCode(value)).map((m) => m[0]).join('-');

bool isRecoveryCode(String value) {
  final code = normalizeRecoveryCode(value);
  return code.length == recoveryCodeLength &&
      code.split('').every(recoveryCodeAlphabet.contains);
}

enum ChatEncryptionPhase { off, setup, locked, ready }

class ChatEncryptionStatus extends Equatable {
  const ChatEncryptionStatus({
    this.phase = ChatEncryptionPhase.off,
    this.canManage = false,
    this.hasRecoveryCode = false,
    this.hasCompanyKey = false,
    this.autoKeys = false,
  });

  final ChatEncryptionPhase phase;
  final bool canManage;
  final bool hasRecoveryCode;
  final bool hasCompanyKey;
  final bool autoKeys;

  String get title => autoKeys ? 'Шифрование' : 'Сквозное шифрование';

  @override
  List<Object?> get props => [
    phase,
    canManage,
    hasRecoveryCode,
    hasCompanyKey,
    autoKeys,
  ];
}

class ChatKeyHolder extends Equatable {
  const ChatKeyHolder({required this.userId, this.fingerprint});

  final int userId;
  final String? fingerprint;

  @override
  List<Object?> get props => [userId, fingerprint];
}

class ChatRoomEncryption extends Equatable {
  const ChatRoomEncryption({
    required this.supported,
    required this.active,
    required this.members,
  });

  final bool supported;
  final bool active;
  final List<ChatKeyHolder> members;

  List<int> get waitingFor => [
    for (final member in members)
      if (member.fingerprint == null) member.userId,
  ];

  @override
  List<Object?> get props => [supported, active, members];
}

class ChatDeviceRequest extends Equatable {
  const ChatDeviceRequest({required this.id, required this.label});

  final int id;
  final String label;

  @override
  List<Object?> get props => [id, label];
}

class CompanyKeyDraft {
  const CompanyKeyDraft({required this.publicKey, required this.fileText});

  final String publicKey;
  final String fileText;
}

class RecoveryCodeDraft {
  const RecoveryCodeDraft({required this.code, required this.save});

  final String code;
  final Future<void> Function() save;
}

class EncryptionProblem extends ServerException {
  const EncryptionProblem(super.message);
}

class DeviceCancel {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;
}
