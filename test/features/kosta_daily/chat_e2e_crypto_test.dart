import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/kosta_daily/data/e2e/e2e_crypto.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_encryption.dart';

void main() {
  final web =
      jsonDecode(
            File(
              'test/features/kosta_daily/fixtures/web_e2e.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  E2eIdentity identity(String name) => E2eIdentity(
    publicKey: (web[name] as Map)['publicKey'] as String,
    secret: base64Decode((web[name] as Map)['secret'] as String),
  );
  String text(String name) => web[name] as String;
  const context = (roomId: 7, epoch: 3, senderId: 2, recipientId: 1);

  group('Данные, зашифрованные в вебе, открываются в приложении', () {
    test('Ключ сотрудника', () {
      final me = identity('me');
      final imported = importIdentity(me.secret);
      expect(imported.publicKey, me.publicKey);
      expect(keyFingerprint(me.publicKey), text('fingerprint'));
    });

    test('Ключ чата', () {
      final key = openRoomKey(
        identity('me'),
        text('wrapped'),
        identity('peer').publicKey,
        context,
      );
      expect(base64Encode(key), text('roomKey'));
      expect(
        () => openRoomKey(
          identity('me'),
          text('wrapped'),
          identity('company').publicKey,
          context,
        ),
        throwsA(isA<DecryptException>()),
      );
    });

    test('Копии ключа: код, компания, другое устройство', () {
      final me = identity('me');
      expect(openWithCode(text('backup'), text('code'), 1), me.secret);
      expect(
        openWithCode(
          text('backup'),
          text('code').toLowerCase().replaceAll('-', ' '),
          1,
        ),
        me.secret,
      );
      expect(
        openWithCompany(
          readCompanyKeyFile(text('companyFile')),
          text('escrow'),
          1,
        ),
        me.secret,
      );
      expect(
        openFromDevice(identity('device'), text('deviceSealed'), 1, 5),
        me.secret,
      );
    });

    test('Число подтверждения устройства', () {
      final key = identity('device').publicKey;
      expect(deviceCommitment(key, text('nonceA')), text('commitment'));
      expect(deviceNumber(key, text('nonceA'), text('nonceB')), text('number'));
    });

    test('Сообщение, задача и файл', () {
      final key = base64Decode(text('roomKey'));
      expect(cipherEpoch(text('text')), 3);
      expect(
        openText(key, text('text'), bodyContext(7, 3, 2, SealedKind.message)),
        '{"text":"Привет 👋"}',
      );
      expect(
        openText(key, text('task'), bodyContext(7, 3, 0, SealedKind.task)),
        'Позвонить',
      );
      final bytes = base64Decode(text('fileBytes'));
      expect(
        utf8.decode(
          decryptBytes(key, bytes, bodyContext(7, 3, 2, SealedKind.file)),
        ),
        text('filePlain'),
      );
    });

    test('Файл ключа компании совпадает буква в букву', () {
      expect(companyKeyFile(identity('company').secret), text('companyFile'));
    });
  });

  test('Подделка, чужой автор и чужой чат не открываются', () {
    final key = randomBytes(32);
    final own = bodyContext(7, 1, 2, SealedKind.message);
    final sealed = sealText(key, 1, 'тайна', own);
    expect(openText(key, sealed, own), 'тайна');
    for (final other in [
      bodyContext(7, 1, 3, SealedKind.message),
      bodyContext(8, 1, 2, SealedKind.message),
      bodyContext(7, 2, 2, SealedKind.message),
    ]) {
      expect(
        () => openText(key, sealed, other),
        throwsA(isA<DecryptException>()),
      );
    }
    final bytes = encryptBytes(key, Uint8List.fromList([1, 2, 3]), own);
    bytes[bytes.length - 1] ^= 1;
    expect(
      () => decryptBytes(key, bytes, own),
      throwsA(isA<DecryptException>()),
    );
    expect(
      () => openText(key, 'e2e1.1.мусор', own),
      throwsA(isA<DecryptException>()),
    );
  });

  test('Точка вне кривой не принимается как ключ', () {
    final bad = base64Decode(identity('me').publicKey);
    bad[64] ^= 1;
    expect(
      () => sealForCompany(randomBytes(8), base64Encode(bad), 1),
      throwsA(isA<DecryptException>()),
    );
  });

  test('Код восстановления', () {
    final code = newRecoveryCode();
    expect(
      code,
      matches(RegExp(r'^([0-9A-HJKMNP-TV-Z]{5}-){4}[0-9A-HJKMNP-TV-Z]{5}$')),
    );
    expect(isRecoveryCode(code), isTrue);
    expect(isRecoveryCode(code.substring(1)), isFalse);
    expect(normalizeRecoveryCode('o-i l'), '011');
    final me = identity('me');
    expect(openWithCode(sealWithCode(me.secret, code, 4), code, 4), me.secret);
    expect(
      () => openWithCode(sealWithCode(me.secret, code, 4), code, 5),
      throwsA(isA<DecryptException>()),
    );
  });
}
