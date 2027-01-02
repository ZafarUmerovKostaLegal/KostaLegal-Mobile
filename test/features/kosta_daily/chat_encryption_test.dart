import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_socket.dart';
import 'package:kosta_legal/features/kosta_daily/data/e2e/e2e_crypto.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_encryption.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_repository.dart';

import 'support/fake_e2e_server.dart';

Matcher _problem(String text) =>
    throwsA(predicate((e) => '$e'.contains(text), 'сообщает «$text»'));

Future<void> _until(bool Function() ready) async {
  while (!ready()) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

void main() {
  late FakeE2eServer server;
  late String companyFile;
  late Directory folder;

  setUp(() {
    server = FakeE2eServer();
    final company = generateIdentity();
    server.companyKey = company.publicKey;
    companyFile = companyKeyFile(company.secret);
    folder = Directory.systemTemp.createTempSync('e2e-test');
  });

  tearDown(() => folder.deleteSync(recursive: true));

  String file(String name, String text) =>
      (File('${folder.path}/$name')..writeAsStringSync(text)).path;

  Future<({E2eClient anna, E2eClient boris, String annaCode, String borisCode})>
  pair() async {
    final anna = E2eClient(server, 1);
    final annaCode = await anna.register();
    final boris = E2eClient(server, 2);
    final borisCode = await boris.register();
    anna.session.reset();
    return (anna: anna, boris: boris, annaCode: annaCode, borisCode: borisCode);
  }

  test('Пока ключ есть не у всех, чат остаётся обычным', () async {
    final anna = E2eClient(server, 1);
    await anna.register();
    await anna.chat.sendMessage(e2eRoom, body: 'ещё открыто');
    expect(server.messages.single['body'], 'ещё открыто');
    expect(server.epoch, 0);
    await anna.encryption.turnOn(e2eRoom);
    expect(server.epoch, 1);
  });

  test('Коллега читает текст, а сервер видит только шифр', () async {
    final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
    final sent = await anna.chat.sendMessage(e2eRoom, body: 'Встреча в 10 🔥');
    expect(sent.body, 'Встреча в 10 🔥');
    expect(await boris.bodies(), ['Встреча в 10 🔥']);
    expect(
      (await boris.chat.getPins(e2eRoom)).items.single.preview,
      'Встреча в 10 🔥',
    );
    expect(server.stored, isNot(contains('Встреча')));
  });

  test('Опросы, чек-листы, подписи, имена и содержимое файлов', () async {
    final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
    await anna.chat.createPoll(
      e2eRoom,
      const NewPoll(question: 'Секретный вопрос', options: ['Секрет А', 'Б']),
    );
    await anna.chat.createChecklist(
      e2eRoom,
      const NewChecklist(title: 'Секретный список', tasks: ['Секрет В']),
    );
    await anna.chat.uploadMessage(
      e2eRoom,
      filePath: file('Секрет.pdf', 'секрет файла'),
      fileName: 'Секрет.pdf',
      body: 'Секретная подпись',
    );
    final [poll, checklist, upload] = await boris.read();
    expect(poll.poll!.question, 'Секретный вопрос');
    expect([for (final o in poll.poll!.options) o.text], ['Секрет А', 'Б']);
    expect(checklist.checklist!.title, 'Секретный список');
    expect(checklist.checklist!.tasks.single.text, 'Секрет В');
    expect(upload.body, 'Секретная подпись');
    expect(upload.attachments.single.fileName, 'Секрет.pdf');
    expect(upload.attachments.single.contentType, 'application/pdf');
    expect(utf8.decode(await boris.chat.getAttachmentFile(3)), 'секрет файла');
    expect(server.stored.toLowerCase(), isNot(contains('секрет')));
    expect(server.stored, contains('encrypted.bin'));
    expect(
      utf8.decode(server.files[3]!, allowMalformed: true),
      isNot(contains('секрет')),
    );
  });

  test('Подменённый файл и запрещённые типы не проходят', () async {
    final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
    await anna.chat.uploadMessage(e2eRoom, filePath: file('a.txt', 'а'));
    await boris.read();
    server.files[1] = Uint8List(64);
    await expectLater(
      boris.chat.getAttachmentFile(1),
      _problem('подменён или повреждён'),
    );
    await expectLater(
      anna.chat.uploadMessage(e2eRoom, filePath: file('run.EXE', 'x')),
      _problem('отправлять нельзя'),
    );
  });

  test('Сообщение, приписанное другому автору, не открывается', () async {
    final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'от Анны');
    server.messages.single['authorUserId'] = 2;
    expect(await boris.bodies(), ['Сообщение повреждено']);
  });

  test('Новое устройство открывает историю по коду', () async {
    final (:anna, boris: _, :annaCode, borisCode: _) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'история');
    final phone = E2eClient(server, 1);
    expect((await phone.encryption.status()).phase, ChatEncryptionPhase.locked);
    expect(await phone.bodies(), ['На этом устройстве ещё нет вашего ключа']);
    await expectLater(
      phone.chat.sendMessage(e2eRoom, body: 'x'),
      _problem('ещё нет вашего ключа'),
    );
    await expectLater(
      phone.encryption.unlockWithCode(newRecoveryCode()),
      _problem('Код не подходит'),
    );
    await phone.encryption.unlockWithCode(
      annaCode.toLowerCase().replaceAll('-', ' '),
    );
    expect(await phone.bodies(), ['история']);
    await phone.encryption.forgetThisDevice();
    expect((await phone.encryption.status()).phase, ChatEncryptionPhase.locked);
  });

  test('Администратор выдаёт новый код по ключу компании', () async {
    final (:anna, boris: _, annaCode: _, :borisCode) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'важное');
    await expectLater(
      anna.encryption.reissueCode(2, companyKeyFile(generateIdentity().secret)),
      _problem('не от текущего'),
    );
    await expectLater(
      anna.encryption.reissueCode(2, 'просто текст'),
      _problem('не файл ключа'),
    );
    expect(await anna.encryption.usersWithKeys(), [1, 2]);
    final fresh = await anna.encryption.reissueCode(2, companyFile);
    final laptop = E2eClient(server, 2);
    await expectLater(
      laptop.encryption.unlockWithCode(borisCode),
      _problem('Код не подходит'),
    );
    await laptop.encryption.unlockWithCode(fresh);
    expect(await laptop.bodies(), ['важное']);
  });

  test('Новый участник получает историю, когда коллега в сети', () async {
    final (:anna, boris: _, annaCode: _, borisCode: _) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'до прихода');
    server.members.add(3);
    final vera = E2eClient(server, 3);
    await vera.register();
    expect((await vera.bodies()).single, contains('Ключ ещё не получен'));
    await vera.chat.sendMessage(e2eRoom, body: 'я уже пишу');
    expect(server.epoch, 2);
    await anna.session.handleUpdate();
    await vera.session.handleUpdate();
    expect(await vera.bodies(), ['до прихода', 'я уже пишу']);
    expect(await anna.bodies(), ['до прихода', 'я уже пишу']);
  });

  test('После ухода участника ключ меняется', () async {
    final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'вместе');
    await boris.read();
    server.members.remove(2);
    await anna.chat.sendMessage(e2eRoom, body: 'уже без Бориса');
    expect(server.epoch, 2);
    expect(
      [
        for (final key in server.keys)
          if (key['epoch'] == 2) key['userId'],
      ],
      [1],
    );
    expect((await boris.bodies()).last, contains('Ключ ещё не получен'));
  });

  test('Подмена ключа собеседника останавливает отправку', () async {
    final (:anna, boris: _, annaCode: _, borisCode: _) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'первое');
    server.users[2]!['publicKey'] = generateIdentity().publicKey;
    server.keys.add({
      'roomId': e2eRoom,
      'epoch': 1,
      'userId': 9,
      'senderId': 1,
      'wrapped': 'x',
    });
    await expectLater(
      anna.chat.sendMessage(e2eRoom, body: 'второе'),
      _problem('подменён'),
    );
    expect(server.messages, hasLength(1));
  });

  test('Зашифрованный чат никогда не получает открытый текст', () async {
    final (:anna, boris: _, annaCode: _, borisCode: _) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'первое');
    for (final spoil in [
      () {
        server.epoch = 0;
        server.keys.clear();
      },
      () => server.companyKey = null,
    ]) {
      spoil();
      final again = E2eClient(server, 1, store: anna.store);
      await expectLater(
        again.chat.sendMessage(e2eRoom, body: 'секрет'),
        _problem('не отправлено'),
      );
    }
    expect(server.messages, hasLength(1));
  });

  test('Ключ чата, придуманный сервером, не принимается', () async {
    final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
    await anna.chat.sendMessage(e2eRoom, body: 'первое');
    server.keys.firstWhere((k) => k['userId'] == 2)['wrapped'] = sealRoomKey(
      randomBytes(32),
      generateIdentity(),
      server.users[2]!['publicKey'] as String,
      (roomId: e2eRoom, epoch: 1, senderId: 1, recipientId: 2),
    );
    boris.session.reset();
    expect((await boris.bodies()).single, contains('Ключ ещё не получен'));
  });

  test('Ключ создаётся сам, когда администратор включает шифрование', () async {
    final key = server.companyKey;
    server.companyKey = null;
    final anna = E2eClient(server, 1);
    await anna.session.handleUpdate();
    expect((await anna.encryption.status()).phase, ChatEncryptionPhase.off);
    expect(server.users, isEmpty);
    server.companyKey = key;
    await anna.session.handleUpdate();
    final status = await anna.encryption.status();
    expect(status.phase, ChatEncryptionPhase.ready);
    expect(status.hasRecoveryCode, isFalse);
  });

  test('Ключ компании включается только после проверки файла', () async {
    server.companyKey = null;
    final anna = E2eClient(server, 1);
    final draft = await anna.encryption.draftCompanyKey();
    await expectLater(
      anna.encryption.confirmCompanyKey(draft, companyFile),
      _problem('другой файл'),
    );
    expect(server.companyKey, isNull);
    await anna.encryption.confirmCompanyKey(draft, draft.fileText);
    expect(server.companyKey, draft.publicKey);
  });

  test('Потерянный ответ сервера не теряет ключ', () async {
    final anna = E2eClient(server, 1);
    server.intercept = (_, path, answer) =>
        path == '/e2e/me' ? throw const SocketException('нет сети') : answer;
    await expectLater(
      anna.session.handleUpdate(),
      throwsA(isA<SocketException>()),
    );
    server.intercept = null;
    final again = E2eClient(server, 1, store: anna.store);
    expect((await again.encryption.status()).phase, ChatEncryptionPhase.ready);
  });

  test('Новый ключ приходит по сети и экран узнаёт об этом', () async {
    final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
    await boris.chat.connectRealtime();
    final events = <ChatWsInbound>[];
    final sub = boris.chat.realtime.listen(events.add);
    addTearDown(sub.cancel);
    final sent = await anna.chat.sendMessage(e2eRoom, body: 'живое');
    boris.socket.controller.add(const ChatWsKeysEvent());
    await _until(
      () => events.any((event) => event.kind == ChatWsKind.keysChanged),
    );
    boris.socket.controller.add(
      ChatWsMessageEvent(
        roomId: e2eRoom,
        message: ChatMessage(
          id: sent.id,
          roomId: e2eRoom,
          authorUserId: 1,
          messageKind: 'text',
          body: 'заглушка',
          createdAt: sent.createdAt,
          cipher: sent.cipher,
        ),
      ),
    );
    await _until(() => events.any((event) => event.message != null));
    expect(events.last.message!.body, 'живое');
  });

  group('Когда ключи хранит сервер', () {
    Future<ChatEncryptionPhase> phaseOf(E2eClient client) async =>
        (await client.encryption.status()).phase;

    test('История открывается сразу после входа, без ключа компании', () async {
      server
        ..companyKey = null
        ..serverKeys = {};
      final anna = E2eClient(server, 1);
      await anna.session.handleUpdate();
      final boris = E2eClient(server, 2);
      await boris.session.handleUpdate();
      expect(server.users[1], isNot(contains('escrow')));
      expect(server.serverKeys!.keys, [1, 2]);
      await boris.chat.sendMessage(e2eRoom, body: 'история');
      expect(server.messages.single['cipher'], isNotNull);
      final phone = E2eClient(server, 1);
      final status = await phone.encryption.status();
      expect(status.phase, ChatEncryptionPhase.ready);
      expect(status.autoKeys, isTrue);
      expect(status.hasCompanyKey, isFalse);
      expect(await phone.bodies(), ['история']);
      await phone.chat.sendMessage(e2eRoom, body: 'ответ');
      expect(await boris.bodies(), ['история', 'ответ']);
      server.serverKeys!.clear();
      expect(
        await phaseOf(E2eClient(server, 1, store: phone.store)),
        ChatEncryptionPhase.ready,
      );
    });

    test('При наличии ключа компании копия для неё создаётся', () async {
      server.serverKeys = {};
      final anna = E2eClient(server, 1);
      await anna.session.handleUpdate();
      expect(server.users[1]!['escrow'], isNotEmpty);
      expect((await anna.encryption.status()).hasCompanyKey, isTrue);
    });

    test('Прежнее устройство отдаёт ключ, ожидающее открывается', () async {
      final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
      await boris.chat.sendMessage(e2eRoom, body: 'история');
      server.serverKeys = {};
      final phone = E2eClient(server, 1);
      final waiting = await phone.encryption.status();
      expect(waiting.phase, ChatEncryptionPhase.locked);
      expect(waiting.autoKeys, isTrue);
      await phone.encryption.checkServerKey();
      expect(await phaseOf(phone), ChatEncryptionPhase.locked);
      expect(
        await phaseOf(E2eClient(server, 1, store: anna.store)),
        ChatEncryptionPhase.ready,
      );
      phone.encryption.listen();
      addTearDown(phone.encryption.stop);
      final opened = phone.encryption.changes.first;
      phone.socket.controller.add(const ChatWsKeysEvent());
      await opened;
      expect(await phaseOf(phone), ChatEncryptionPhase.ready);
      expect(await phone.bodies(), ['история']);
    });

    test('Ключ отдаётся один раз', () async {
      server.serverKeys = {};
      final asked = <String>[];
      server.intercept = (_, path, answer) {
        asked.add(path);
        return answer;
      };
      final anna = E2eClient(server, 1);
      await anna.session.handleUpdate();
      await anna.session.restart();
      expect(asked.where((path) => path == '/e2e/me/server-key'), hasLength(1));
      expect(asked, isNot(contains('/e2e/me/server-key/open')));
    });

    test('Сбой отправки ключа не мешает, следующий запуск повторяет', () async {
      final (:anna, boris: _, annaCode: _, borisCode: _) = await pair();
      server.serverKeys = {};
      server.intercept = (_, path, answer) {
        if (path != '/e2e/me/server-key') return answer;
        server.serverKeys!.clear();
        throw const SocketException('нет сети');
      };
      expect(await phaseOf(anna), ChatEncryptionPhase.ready);
      expect(server.serverKeys, isEmpty);
      server.intercept = null;
      await anna.session.restart();
      expect(server.serverKeys!.keys, [1]);
    });

    test('Сервер без этого режима ключ не получает', () async {
      final asked = <String>[];
      server.intercept = (_, path, answer) {
        asked.add(path);
        return answer;
      };
      await pair();
      expect(await phaseOf(E2eClient(server, 1)), ChatEncryptionPhase.locked);
      expect(asked.where((path) => path.contains('server-key')), isEmpty);
    });

    test('Чужой или повреждённый ключ не принимается', () async {
      await pair();
      for (final secret in [
        'NQ==',
        'не base64',
        '',
        base64Encode(generateIdentity().secret),
      ]) {
        server.serverKeys = {1: secret};
        final phone = E2eClient(server, 1);
        expect(await phaseOf(phone), ChatEncryptionPhase.locked);
        expect(phone.store.values.keys, isNot(contains('identity:1')));
      }
    });

    test('Администратор подключает остальных файлом ключа', () async {
      await pair();
      server.serverKeys = {};
      final boss = E2eClient(server, 1);
      final waiting = await boss.encryption.usersWithoutServerKey();
      expect(waiting, [1, 2]);
      await expectLater(
        boss.encryption.keepKeysWithCompanyFile(
          waiting,
          companyKeyFile(generateIdentity().secret),
        ),
        _problem('не от текущего ключа'),
      );
      server.users[1]!['escrow'] = '';
      expect(
        await boss.encryption.keepKeysWithCompanyFile(waiting, companyFile),
        [1],
      );
      expect(await boss.encryption.usersWithoutServerKey(), [1]);
      expect(await phaseOf(E2eClient(server, 2)), ChatEncryptionPhase.ready);
    });
  });

  group('Подтверждение нового устройства', () {
    Future<
      ({
        E2eClient anna,
        E2eClient phone,
        Future<String> digits,
        Future<void> done,
        DeviceCancel cancel,
      })
    >
    start() async {
      final (:anna, :boris, annaCode: _, borisCode: _) = await pair();
      await boris.chat.sendMessage(e2eRoom, body: 'история');
      final phone = E2eClient(server, 1);
      final cancel = DeviceCancel();
      String? shown;
      final done = phone.encryption.requestKeyFromDevice(
        (value) => shown = value,
        cancel,
      )..ignore();
      await _until(() => server.devices.isNotEmpty);
      return (
        anna: anna,
        phone: phone,
        digits: _until(() => shown != null).then((_) => shown!),
        done: done,
        cancel: cancel,
      );
    }

    test('Ключ передаётся после ввода числа', () async {
      final (:anna, :phone, :digits, :done, cancel: _) = await start();
      final request = await anna.encryption.waitingDevice();
      expect(request!.label, 'Приложение, тест');
      expect(await phone.encryption.waitingDevice(), isNull);
      final check = await anna.encryption.acceptDevice(
        request.id,
        DeviceCancel(),
      );
      final shown = await digits;
      expect(shown, matches(RegExp(r'^\d{3} \d{3}$')));
      expect(await check(shown == '000 000' ? '111111' : '000000'), isFalse);
      expect(await check(shown.replaceAll(' ', '')), isTrue);
      await done;
      expect(await phone.bodies(), ['история']);
      expect(await anna.encryption.waitingDevice(), isNull);
    });

    test('Три неверных числа закрывают запрос', () async {
      final (:anna, :phone, :digits, :done, cancel: _) = await start();
      final check = await anna.encryption.acceptDevice(1, DeviceCancel());
      final wrong = await digits == '000 000' ? '111111' : '000000';
      expect(await check(wrong), isFalse);
      expect(await check(wrong), isFalse);
      await expectLater(check(wrong), _problem('три раза'));
      await expectLater(done, _problem('отклонили'));
      expect(server.devices.single['sealed'], isNull);
      expect(phone.store.values.keys, isNot(contains('identity:1')));
    });

    test('Отказ и отмена', () async {
      final (:anna, :phone, digits: _, :done, cancel: _) = await start();
      await anna.encryption.declineDevice(1);
      await expectLater(done, _problem('отклонили'));
      final cancel = DeviceCancel();
      final again = phone.encryption.requestKeyFromDevice((_) {}, cancel)
        ..ignore();
      await _until(() => server.devices.length == 2);
      cancel.cancel();
      await expectLater(again, _problem('Отменено'));
      expect(server.devices.last['declined'], isTrue);
    });

    test('Замечает ключ, который подставил сервер', () async {
      final (:anna, phone: _, digits: _, done: _, :cancel) = await start();
      final fake = generateIdentity().publicKey;
      final nonce = base64Encode(randomBytes(32));
      server.intercept = (me, path, answer) =>
          path == '/e2e/devices/1' && answer['requestKey'] != null
          ? {
              ...answer,
              'commitment': deviceCommitment(fake, nonce),
              'requestKey': fake,
              'requestNonce': nonce,
            }
          : answer;
      await expectLater(
        anna.encryption.acceptDevice(1, DeviceCancel()),
        _problem('подменён'),
      );
      cancel.cancel();
    });
  });
}
