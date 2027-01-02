import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../../../core/error/exceptions.dart';
import '../domain/entities/chat_encryption.dart';
import '../domain/repositories/chat_encryption_repository.dart';
import 'chat_socket.dart';
import 'e2e/crypto_runner.dart';
import 'e2e/e2e_api.dart';
import 'e2e/e2e_crypto.dart';
import 'e2e/e2e_messages.dart';
import 'e2e/e2e_session.dart';

class ChatEncryptionRepositoryImpl implements ChatEncryptionRepository {
  ChatEncryptionRepositoryImpl({
    required this.session,
    required ChatSocket socket,
    required String deviceLabel,
    this.pollEvery = const Duration(seconds: 2),
    Duration Function()? syncDelay,
  }) : _socket = socket,
       _deviceLabel = deviceLabel,
       _syncDelay = syncDelay ?? _randomDelay,
       messages = E2eMessages(session);

  static const _maxTries = 3;

  static Duration _randomDelay() =>
      Duration(milliseconds: Random().nextInt(1500));

  final E2eSession session;
  final E2eMessages messages;
  final Duration pollEvery;
  final ChatSocket _socket;
  final String _deviceLabel;
  final Duration Function() _syncDelay;
  final _signals = StreamController<void>.broadcast();
  StreamSubscription<ChatWsEvent>? _sub;
  Timer? _timer;

  E2eApi get _api => session.api;
  CryptoRunner get _run => session.run;

  void listen() {
    _sub ??= _socket.events.listen((event) {
      if (event is ChatWsConnected ||
          event is ChatWsKeysEvent ||
          event is ChatWsMembersEvent) {
        _schedule();
      }
      if (event is ChatWsConnected || event is ChatWsDeviceEvent) {
        _signals.add(null);
      }
    });
  }

  void _schedule() {
    _timer ??= Timer(_syncDelay(), () {
      _timer = null;
      session.handleUpdate().ignore();
    });
  }

  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    session.reset();
    final sub = _sub;
    _sub = null;
    await sub?.cancel();
  }

  @override
  Stream<void> get changes => session.changes;

  @override
  Stream<void> get deviceSignals => _signals.stream;

  @override
  Future<ChatEncryptionStatus> status() async {
    final current = await session.current();
    return ChatEncryptionStatus(
      phase: current.phase,
      canManage: current.canManage,
      hasRecoveryCode: current.backup != null,
      hasCompanyKey: current.companyKey != null,
      autoKeys: current.autoKeys,
    );
  }

  Future<T> _readable<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DecryptException catch (error) {
      throw EncryptionProblem(error.message);
    }
  }

  @override
  Future<ChatRoomEncryption> room(int roomId) async {
    final state = await session.roomState(roomId, fresh: true);
    return ChatRoomEncryption(
      supported: state.supported,
      active: state.epoch > 0,
      members: [
        for (final (:userId, :publicKey) in state.members)
          ChatKeyHolder(
            userId: userId,
            fingerprint: publicKey == null ? null : keyFingerprint(publicKey),
          ),
      ],
    );
  }

  @override
  Future<void> turnOn(int roomId) => _readable(() async {
    final active = await session.withRoomKey(
      roomId,
      (key) async => key,
      turnOn: true,
    );
    if (active == null) {
      throw const EncryptionProblem('Не удалось включить шифрование');
    }
  });

  @override
  Future<CompanyKeyDraft> draftCompanyKey() async {
    final created = await _run((_) => generateIdentity(), null);
    return CompanyKeyDraft(
      publicKey: created.publicKey,
      fileText: companyKeyFile(created.secret),
    );
  }

  @override
  Future<void> confirmCompanyKey(CompanyKeyDraft draft, String fileText) =>
      _readable(() async {
        final read = await _run(readCompanyKeyFile, fileText);
        if (read.publicKey != draft.publicKey) {
          throw const EncryptionProblem(
            'Это другой файл. Выберите тот, что сохранили сейчас',
          );
        }
        await _api.post('/company-key', {'publicKey': draft.publicKey});
        await session.restart();
      });

  @override
  Future<List<int>> usersWithKeys() => _users('userIds');

  @override
  Future<List<int>> usersWithoutServerKey() => _users('withoutServerKey');

  Future<List<int>> _users(String field) async {
    final ids = (await _api.get('/users'))[field];
    return [
      if (ids is List)
        for (final id in ids) e2eInt(id),
    ];
  }

  Future<E2eIdentity> _openCompanyFile(String companyFile) async {
    final current = await session.current();
    final company = await _run(readCompanyKeyFile, companyFile);
    if (company.publicKey != current.companyKey) {
      throw const EncryptionProblem('Этот файл не от текущего ключа компании');
    }
    return company;
  }

  Future<Uint8List> _openEscrow(E2eIdentity company, int userId) async {
    final raw = await _api.get('/users/$userId/escrow');
    final escrow = e2eText(raw['escrow']) ?? '';
    final secret = await _run(
      (box) => openWithCompany(box.company, box.escrow, box.userId),
      (company: company, escrow: escrow, userId: userId),
    );
    if ((await _run(importIdentity, secret)).publicKey != raw['publicKey']) {
      throw const EncryptionProblem(
        'Ключ сотрудника не совпадает с сохранённой копией',
      );
    }
    return secret;
  }

  @override
  Future<List<int>> keepKeysWithCompanyFile(
    List<int> userIds,
    String companyFile,
  ) => _readable(() async {
    final company = await _openCompanyFile(companyFile);
    final failed = <int>[];
    for (final userId in userIds) {
      try {
        final secret = await _openEscrow(company, userId);
        await _api.post('/users/$userId/server-key', {
          'secret': base64Encode(secret),
        });
      } catch (_) {
        failed.add(userId);
      }
    }
    return failed;
  });

  @override
  Future<String> reissueCode(int userId, String companyFile) =>
      _readable(() async {
        final secret = await _openEscrow(
          await _openCompanyFile(companyFile),
          userId,
        );
        final code = newRecoveryCode();
        await _api.post('/users/$userId/backup', {
          'backup': sealWithCode(secret, code, userId),
        });
        return code;
      });

  @override
  Future<void> createIdentity() => _readable(session.createIdentity);

  @override
  Future<void> checkServerKey() => _readable(session.handleUpdate);

  E2eIdentity _identityOf(E2eSessionState current) =>
      current.identity ??
      (throw const EncryptionProblem('На этом устройстве нет ключа'));

  @override
  Future<RecoveryCodeDraft> draftRecoveryCode() async {
    final current = await session.current();
    final code = newRecoveryCode();
    final backup = sealWithCode(
      _identityOf(current).secret,
      code,
      current.userId,
    );
    return RecoveryCodeDraft(
      code: code,
      save: () async {
        await _api.post('/me/backup', {'backup': backup});
        await session.restart();
      },
    );
  }

  @override
  Future<void> unlockWithCode(String code) async {
    final current = await session.restart();
    final backup = current.backup;
    if (backup == null) {
      throw const EncryptionProblem(
        'Для вас ещё нет кода. Попросите администратора выдать его',
      );
    }
    final E2eIdentity opened;
    try {
      final secret = openWithCode(backup, code, current.userId);
      opened = await _run(importIdentity, secret);
    } catch (_) {
      throw const EncryptionProblem(
        'Код не подходит. Проверьте его и попробуйте ещё раз',
      );
    }
    await session.adopt(opened);
  }

  @override
  Future<void> forgetThisDevice() => session.forget();

  Future<T> _waitFor<T>(
    int id,
    DeviceCancel cancel,
    T? Function(Map<String, dynamic> state) pick,
  ) async {
    while (true) {
      if (cancel.isCancelled) throw const EncryptionProblem('Отменено');
      var state = <String, dynamic>{};
      try {
        state = await _api.get('/devices/$id');
      } on ServerException catch (error) {
        if ((error.statusCode ?? 0) < 500) rethrow;
      } on NetworkException {
        state = {};
      } on TimeoutException {
        state = {};
      }
      if (state['declined'] == true) {
        throw const EncryptionProblem('На другом устройстве запрос отклонили');
      }
      final found = pick(state);
      if (found != null) return found;
      await Future<void>.delayed(pollEvery);
    }
  }

  @override
  Future<void> requestKeyFromDevice(
    void Function(String digits) onNumber,
    DeviceCancel cancel,
  ) async {
    final userId = (await session.current()).userId;
    final device = await _run((_) => generateIdentity(), null);
    final nonce = base64Encode(randomBytes(32));
    if (cancel.isCancelled) throw const EncryptionProblem('Отменено');
    final id = e2eInt(
      (await _api.post('/devices', {
        'commitment': deviceCommitment(device.publicKey, nonce),
        'label': _deviceLabel,
      }))['id'],
    );
    try {
      final helperNonce = await _waitFor(
        id,
        cancel,
        (state) => e2eText(state['helperNonce']),
      );
      await _api.post('/devices/$id/reveal', {
        'requestKey': device.publicKey,
        'nonce': nonce,
      });
      onNumber(deviceNumber(device.publicKey, nonce, helperNonce));
      final sealed = await _waitFor(
        id,
        cancel,
        (state) => e2eText(state['sealed']),
      );
      final received = await _run(
        (box) => importIdentity(
          openFromDevice(box.device, box.sealed, box.userId, box.id),
        ),
        (device: device, sealed: sealed, userId: userId, id: id),
      );
      await session.adopt(received);
    } catch (error) {
      await declineDevice(id);
      if (error is DecryptException) {
        throw const EncryptionProblem(
          'Ключ пришёл повреждённым. Начните заново',
        );
      }
      rethrow;
    }
  }

  @override
  Future<ChatDeviceRequest?> waitingDevice() async {
    if ((await session.current()).phase != ChatEncryptionPhase.ready) {
      return null;
    }
    final request = (await _api.get('/devices/waiting'))['request'];
    return request is Map
        ? ChatDeviceRequest(
            id: e2eInt(request['id']),
            label: e2eText(request['label']) ?? '',
          )
        : null;
  }

  @override
  Future<void> declineDevice(int id) async {
    try {
      await _api.post('/devices/$id/decline');
    } catch (_) {
      return;
    }
  }

  @override
  Future<DeviceNumberCheck> acceptDevice(int id, DeviceCancel cancel) async {
    final current = await session.current();
    final secret = _identityOf(current).secret;
    final commitment = (await _api.get('/devices/$id'))['commitment'];
    final nonce = base64Encode(randomBytes(32));
    await _api.post('/devices/$id/accept', {'nonce': nonce});
    final (requestKey, requestNonce) = await _waitFor(id, cancel, (state) {
      final key = e2eText(state['requestKey']);
      final value = e2eText(state['requestNonce']);
      return key != null && value != null ? (key, value) : null;
    });
    if (deviceCommitment(requestKey, requestNonce) != commitment) {
      await declineDevice(id);
      throw const EncryptionProblem(
        'Ключ нового устройства подменён. Сообщите администратору',
      );
    }
    final digits = RegExp(r'\D');
    final expected = deviceNumber(
      requestKey,
      requestNonce,
      nonce,
    ).replaceAll(digits, '');
    var tries = 0;
    return (typed) async {
      if (typed.replaceAll(digits, '') == expected) {
        await _api.post('/devices/$id/approve', {
          'sealed': await _run(
            (box) => sealForDevice(box.secret, box.key, box.userId, box.id),
            (secret: secret, key: requestKey, userId: current.userId, id: id),
          ),
        });
        return true;
      }
      if (++tries < _maxTries) return false;
      await declineDevice(id);
      throw const EncryptionProblem(
        'Число не совпало три раза. Начните заново на новом устройстве',
      );
    };
  }
}
