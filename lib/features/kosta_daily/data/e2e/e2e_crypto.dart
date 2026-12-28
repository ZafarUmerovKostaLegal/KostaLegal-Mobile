import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import '../../domain/entities/chat_encryption.dart';
import 'aes_gcm.dart';

class DecryptException implements Exception {
  const DecryptException([this.message = 'Не удалось расшифровать данные']);

  final String message;

  @override
  String toString() => message;
}

class E2eIdentity {
  const E2eIdentity({required this.publicKey, required this.secret});

  final String publicKey;
  final Uint8List secret;
}

typedef RoomKeyContext = ({
  int roomId,
  int epoch,
  int senderId,
  int recipientId,
});

enum SealedKind { message, file, task }

const _publicKeyBytes = 65;
const _ivBytes = 12;
const _saltBytes = 16;
const _cipherPrefix = 'e2e1';
const _companyFileTitle = 'Kosta Daily: ключ компании';

const _pkcs8Head = [
  0x30,
  0x81,
  0x87,
  0x02,
  0x01,
  0x00,
  0x30,
  0x13,
  0x06,
  0x07,
  0x2a,
  0x86,
  0x48,
  0xce,
  0x3d,
  0x02,
  0x01,
  0x06,
  0x08,
  0x2a,
  0x86,
  0x48,
  0xce,
  0x3d,
  0x03,
  0x01,
  0x07,
  0x04,
  0x6d,
  0x30,
  0x6b,
  0x02,
  0x01,
  0x01,
  0x04,
  0x20,
];
const _pkcs8PublicMark = [0xa1, 0x44, 0x03, 0x42, 0x00];

final _curve = ECCurve_secp256r1();
final _random = Random.secure();

Uint8List randomBytes(int length) {
  final out = Uint8List(length);
  for (var i = 0; i < length; i++) {
    out[i] = _random.nextInt(256);
  }
  return out;
}

Uint8List _join(List<List<int>> parts) {
  final out = BytesBuilder(copy: false);
  parts.forEach(out.add);
  return out.toBytes();
}

Uint8List _utf8(String value) => utf8.encode(value);

BigInt _toBigInt(List<int> bytes) {
  var value = BigInt.zero;
  for (final byte in bytes) {
    value = (value << 8) | BigInt.from(byte);
  }
  return value;
}

Uint8List _toBytes32(BigInt value) {
  final out = Uint8List(32);
  var rest = value;
  final mask = BigInt.from(0xff);
  for (var i = 31; i >= 0; i--) {
    out[i] = (rest & mask).toInt();
    rest >>= 8;
  }
  return out;
}

ECPoint _readPublic(List<int> raw) {
  if (raw.length != _publicKeyBytes || raw.first != 4) {
    throw const DecryptException('Ключ повреждён');
  }
  final x = _toBigInt(raw.sublist(1, 33));
  final y = _toBigInt(raw.sublist(33));
  final prime = (_curve.curve as dynamic).q as BigInt;
  final a = _curve.curve.a!.toBigInteger()!;
  final b = _curve.curve.b!.toBigInteger()!;
  final valid =
      x < prime &&
      y < prime &&
      (y * y - (x * x * x + a * x + b)) % prime == BigInt.zero;
  if (!valid) throw const DecryptException('Ключ повреждён');
  return _curve.curve.createPoint(x, y);
}

Uint8List _publicOf(BigInt secret) {
  final point = (_curve.G * secret)!;
  return _join([
    [4],
    _toBytes32(point.x!.toBigInteger()!),
    _toBytes32(point.y!.toBigInteger()!),
  ]);
}

BigInt _newScalar() {
  while (true) {
    final value = _toBigInt(randomBytes(32));
    if (value > BigInt.zero && value < _curve.n) return value;
  }
}

Uint8List _agree(BigInt secret, List<int> publicKey) {
  final shared = _readPublic(publicKey) * secret;
  if (shared == null || shared.isInfinity) {
    throw const DecryptException('Ключ повреждён');
  }
  return _toBytes32(shared.x!.toBigInteger()!);
}

BigInt _scalarOf(Uint8List pkcs8) {
  const mark = [0x02, 0x01, 0x01, 0x04, 0x20];
  for (var i = 0; i + mark.length + 32 <= pkcs8.length; i++) {
    var found = true;
    for (var j = 0; j < mark.length && found; j++) {
      found = pkcs8[i + j] == mark[j];
    }
    if (!found) continue;
    final start = i + mark.length;
    final value = _toBigInt(pkcs8.sublist(start, start + 32));
    if (value > BigInt.zero && value < _curve.n) return value;
  }
  throw const DecryptException('Ключ повреждён');
}

E2eIdentity generateIdentity() {
  final scalar = _newScalar();
  final publicKey = _publicOf(scalar);
  return E2eIdentity(
    publicKey: base64Encode(publicKey),
    secret: _join([
      _pkcs8Head,
      _toBytes32(scalar),
      _pkcs8PublicMark,
      publicKey,
    ]),
  );
}

E2eIdentity importIdentity(Uint8List secret) => E2eIdentity(
  publicKey: base64Encode(_publicOf(_scalarOf(secret))),
  secret: secret,
);

Uint8List _digest(List<int> data) =>
    SHA256Digest().process(Uint8List.fromList(data));

Uint8List _deriveAes(List<int> secret, List<int> salt, String info) {
  final derivator = HKDFKeyDerivator(SHA256Digest())
    ..init(
      HkdfParameters(
        Uint8List.fromList(secret),
        32,
        Uint8List.fromList(salt),
        _utf8(info),
      ),
    );
  final out = Uint8List(32);
  derivator.deriveKey(null, 0, out, 0);
  return out;
}

Uint8List encryptBytes(Uint8List key, Uint8List data, String context) {
  final iv = randomBytes(_ivBytes);
  return _join([iv, AesGcm(key).seal(iv, data, _utf8(context))]);
}

Uint8List decryptBytes(Uint8List key, Uint8List data, String context) {
  if (data.length < _ivBytes) throw const DecryptException();
  final plain = AesGcm(key).open(
    Uint8List.sublistView(data, 0, _ivBytes),
    Uint8List.sublistView(data, _ivBytes),
    _utf8(context),
  );
  return plain ?? (throw const DecryptException());
}

String _sealTo(
  String recipient,
  Uint8List data,
  String info, {
  E2eIdentity? sender,
}) {
  final oneTime = _newScalar();
  final oneTimePublic = _publicOf(oneTime);
  final to = base64Decode(recipient);
  final key = _deriveAes(
    _join([
      _agree(oneTime, to),
      if (sender != null) _agree(_scalarOf(sender.secret), to),
    ]),
    oneTimePublic,
    info,
  );
  return base64Encode(_join([oneTimePublic, encryptBytes(key, data, info)]));
}

Uint8List _openSealed(
  E2eIdentity me,
  String sealed,
  String info, {
  String? sender,
}) {
  final Uint8List bytes;
  try {
    bytes = base64Decode(sealed);
  } on FormatException {
    throw const DecryptException('Ключ повреждён');
  }
  if (bytes.length <= _publicKeyBytes) {
    throw const DecryptException('Ключ повреждён');
  }
  final oneTimePublic = bytes.sublist(0, _publicKeyBytes);
  final own = _scalarOf(me.secret);
  final key = _deriveAes(
    _join([
      _agree(own, oneTimePublic),
      if (sender != null) _agree(own, base64Decode(sender)),
    ]),
    oneTimePublic,
    info,
  );
  return decryptBytes(key, bytes.sublist(_publicKeyBytes), info);
}

String newRecoveryCode() => formatRecoveryCode(
  [
    for (final byte in randomBytes(recoveryCodeLength))
      recoveryCodeAlphabet[byte & 31],
  ].join(),
);

String _backupInfo(int userId) => 'kosta-daily/backup/$userId';

String sealWithCode(Uint8List secret, String code, int userId) {
  final salt = randomBytes(_saltBytes);
  final info = _backupInfo(userId);
  final key = _deriveAes(_utf8(normalizeRecoveryCode(code)), salt, info);
  return base64Encode(_join([salt, encryptBytes(key, secret, info)]));
}

Uint8List openWithCode(String sealed, String code, int userId) {
  final bytes = base64Decode(sealed);
  final info = _backupInfo(userId);
  final key = _deriveAes(
    _utf8(normalizeRecoveryCode(code)),
    bytes.sublist(0, _saltBytes),
    info,
  );
  return decryptBytes(key, bytes.sublist(_saltBytes), info);
}

String _escrowInfo(int userId) => 'kosta-daily/escrow/$userId';

String sealForCompany(Uint8List secret, String companyKey, int userId) =>
    _sealTo(companyKey, secret, _escrowInfo(userId));

Uint8List openWithCompany(E2eIdentity company, String escrow, int userId) =>
    _openSealed(company, escrow, _escrowInfo(userId));

String _deviceInfo(int userId, int requestId) =>
    'kosta-daily/device/$userId/$requestId';

String sealForDevice(
  Uint8List secret,
  String deviceKey,
  int userId,
  int requestId,
) => _sealTo(deviceKey, secret, _deviceInfo(userId, requestId));

Uint8List openFromDevice(
  E2eIdentity device,
  String sealed,
  int userId,
  int requestId,
) => _openSealed(device, sealed, _deviceInfo(userId, requestId));

String deviceCommitment(String deviceKey, String nonce) => sha256Base64(
  _join([
    _utf8('kosta-daily/device-commitment/'),
    base64Decode(deviceKey),
    base64Decode(nonce),
  ]),
);

String deviceNumber(String deviceKey, String deviceNonce, String helperNonce) {
  final hash = _digest(
    _join([
      _utf8('kosta-daily/device-number/'),
      base64Decode(deviceKey),
      base64Decode(deviceNonce),
      base64Decode(helperNonce),
    ]),
  );
  final number = ByteData.sublistView(hash).getUint32(0) % 1000000;
  final digits = '$number'.padLeft(6, '0');
  return '${digits.substring(0, 3)} ${digits.substring(3)}';
}

String _roomKeyInfo(RoomKeyContext context) =>
    'kosta-daily/room-key/${context.roomId}/${context.epoch}/'
    '${context.senderId}/${context.recipientId}';

String sealRoomKey(
  Uint8List raw,
  E2eIdentity sender,
  String recipient,
  RoomKeyContext context,
) => _sealTo(recipient, raw, _roomKeyInfo(context), sender: sender);

Uint8List openRoomKey(
  E2eIdentity me,
  String sealed,
  String sender,
  RoomKeyContext context,
) => _openSealed(me, sealed, _roomKeyInfo(context), sender: sender);

String bodyContext(int roomId, int epoch, int authorId, SealedKind kind) =>
    'kosta-daily/${kind.name}/$roomId/$epoch/$authorId';

String sealText(Uint8List key, int epoch, String text, String context) =>
    '$_cipherPrefix.$epoch.'
    '${base64Encode(encryptBytes(key, _utf8(text), context))}';

String openText(Uint8List key, String cipher, String context) {
  final parts = cipher.split('.');
  try {
    return utf8.decode(
      decryptBytes(
        key,
        base64Decode(parts.length > 2 ? parts[2] : ''),
        context,
      ),
    );
  } on FormatException {
    throw const DecryptException();
  }
}

int cipherEpoch(String cipher) {
  final parts = cipher.split('.');
  if (parts.length < 2 || parts.first != _cipherPrefix) return 0;
  return int.tryParse(parts[1]) ?? 0;
}

String sha256Base64(List<int> data) => base64Encode(_digest(data));

String keyFingerprint(String publicKey) {
  final hash = _digest(base64Decode(publicKey));
  return [
    for (var i = 0; i < 12; i += 2)
      '${((hash[i] << 8) | hash[i + 1]) % 100000}'.padLeft(5, '0'),
  ].join(' ');
}

String companyKeyFile(Uint8List secret) => [
  _companyFileTitle,
  '',
  'Этим ключом можно открыть любой зашифрованный чат и выдать сотруднику '
      'новый код восстановления.',
  'Храните файл вне сервера, минимум в двух местах. Восстановить его нельзя.',
  '',
  'KEY:${base64Encode(secret)}',
  '',
].join('\r\n');

E2eIdentity readCompanyKeyFile(String text) {
  final found = RegExp('KEY:([A-Za-z0-9+/]+={0,2})').firstMatch(text);
  if (found == null) {
    throw const DecryptException('Это не файл ключа компании');
  }
  try {
    return importIdentity(base64Decode(found[1]!));
  } on FormatException {
    throw const DecryptException('Ключ повреждён');
  }
}
