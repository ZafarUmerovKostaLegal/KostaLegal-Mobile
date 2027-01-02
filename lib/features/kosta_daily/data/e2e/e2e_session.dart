import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/chat_encryption.dart';
import 'crypto_runner.dart';
import 'e2e_api.dart';
import 'e2e_crypto.dart';
import 'e2e_key_store.dart';

class E2eSessionState {
  const E2eSessionState({
    required this.phase,
    required this.userId,
    required this.canManage,
    this.autoKeys = false,
    this.companyKey,
    this.publicKey,
    this.backup,
    this.identity,
  });

  final ChatEncryptionPhase phase;
  final int userId;
  final bool canManage;
  final bool autoKeys;
  final String? companyKey;
  final String? publicKey;
  final String? backup;
  final E2eIdentity? identity;
}

typedef E2eMember = ({int userId, String? publicKey});

class E2eRoomState {
  const E2eRoomState({
    required this.supported,
    required this.epoch,
    required this.stale,
    required this.members,
  });

  final bool supported;
  final int epoch;
  final bool stale;
  final List<E2eMember> members;
}

typedef ActiveRoomKey = ({int epoch, Uint8List key, int authorId});

typedef _SealedKey = ({
  int roomId,
  int epoch,
  int senderId,
  String senderKey,
  String wrapped,
});

enum ReadProblem { locked, missing }

typedef ReadKey = ({Uint8List? key, ReadProblem? problem});

typedef _Id = (int roomId, int epoch);

const _phaseErrors = {
  ChatEncryptionPhase.off:
      'Сервер не подтвердил шифрование этого чата. Сообщение не отправлено',
  ChatEncryptionPhase.setup:
      'Чат зашифрован, а ваш ключ ещё создаётся. Попробуйте через минуту',
  ChatEncryptionPhase.locked:
      'Чат зашифрован, а на этом устройстве ещё нет вашего ключа',
};

class E2eSession {
  E2eSession({
    required E2eApi api,
    required E2eKeyStore store,
    CryptoRunner? run,
    DateTime Function() now = DateTime.now,
  }) : _api = api,
       _store = store,
       _run = run ?? isolateRunner(),
       _now = now;

  static const roomStateLifetime = Duration(seconds: 30);
  static const missingKeyRetry = Duration(seconds: 5);
  static const shareBatch = 500;
  static const _attempts = 3;

  final E2eApi _api;
  final E2eKeyStore _store;
  final CryptoRunner _run;
  final DateTime Function() _now;
  final _changes = StreamController<void>.broadcast();

  Future<E2eSessionState>? _session;
  Future<void>? _syncing;
  Future<void> _identityWork = Future.value();
  final _sealed = <_Id, _SealedKey>{};
  final _opened = <_Id, Future<Uint8List>>{};
  final _missedAt = <_Id, DateTime>{};
  final _rooms = <int, ({DateTime at, Future<E2eRoomState> state})>{};

  Stream<void> get changes => _changes.stream;
  E2eApi get api => _api;
  CryptoRunner get run => _run;

  void _notify() => _changes.add(null);

  void reset() {
    _session = null;
    _syncing = null;
    _sealed.clear();
    _opened.clear();
    _missedAt.clear();
    _rooms.clear();
  }

  String _identityKey(int userId) => 'identity:$userId';
  String _pinKey(int userId, String owner) => 'pin:$userId:$owner';
  String _roomKey(int userId, int roomId) => 'room:$userId:$roomId';

  Future<void> checkPin(int userId, String owner, String publicKey) async {
    final pinned = await _store.read(_pinKey(userId, owner));
    if (pinned == null) {
      await _store.write(_pinKey(userId, owner), publicKey);
    } else if (pinned != publicKey) {
      throw EncryptionProblem(
        owner == 'company'
            ? 'Ключ компании на сервере подменён. Сообщите администратору'
            : 'Ключ шифрования собеседника подменён. Сообщите администратору',
      );
    }
  }

  Future<E2eIdentity?> _loadIdentity(int userId) async {
    final stored = await _store.read(_identityKey(userId));
    return stored == null ? null : _parseIdentity(stored);
  }

  Future<E2eIdentity?> _parseIdentity(String secret) async {
    try {
      return await _run(importIdentity, base64Decode(secret));
    } on FormatException {
      return null;
    } on DecryptException {
      return null;
    }
  }

  Future<void> _saveIdentity(int userId, E2eIdentity identity) =>
      _store.write(_identityKey(userId), base64Encode(identity.secret));

  Future<E2eIdentity?> _identityFromServer(int userId, String publicKey) async {
    final Map<String, dynamic> raw;
    try {
      raw = await _api.post('/me/server-key/open');
    } on ServerException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
    final received = await _parseIdentity(e2eText(raw['secret']) ?? '');
    if (received?.publicKey != publicKey) return null;
    await _saveIdentity(userId, received!);
    return received;
  }

  Future<void> _keepOnServer(E2eIdentity identity) async {
    try {
      await _api.post('/me/server-key', {
        'secret': base64Encode(identity.secret),
      });
    } catch (_) {
      return;
    }
  }

  Future<E2eSessionState> _fetch() async {
    Map<String, dynamic> raw;
    try {
      raw = await _api.get('/status');
    } on ServerException catch (error) {
      if (error.statusCode != 404) rethrow;
      raw = {};
    }
    final userId = e2eInt(raw['userId']);
    final companyKey = e2eText(raw['companyKey']);
    final publicKey = e2eText(raw['publicKey']);
    final autoKeys = raw['autoKeys'] == true;

    E2eSessionState state(ChatEncryptionPhase phase, [E2eIdentity? identity]) =>
        E2eSessionState(
          phase: phase,
          userId: userId,
          canManage: raw['canManage'] == true,
          autoKeys: autoKeys,
          companyKey: companyKey,
          publicKey: publicKey,
          backup: e2eText(raw['backup']),
          identity: identity,
        );

    if (userId == 0 || (companyKey == null && !autoKeys)) {
      return state(ChatEncryptionPhase.off);
    }
    if (companyKey != null) await checkPin(userId, 'company', companyKey);
    if (publicKey == null) return state(ChatEncryptionPhase.setup);
    await checkPin(userId, '$userId', publicKey);
    var identity = await _loadIdentity(userId);
    if (identity?.publicKey != publicKey) {
      identity = autoKeys ? await _identityFromServer(userId, publicKey) : null;
    }
    if (identity == null) return state(ChatEncryptionPhase.locked);
    if (autoKeys && raw['serverKey'] != true) await _keepOnServer(identity);
    return state(ChatEncryptionPhase.ready, identity);
  }

  Future<E2eSessionState> current() {
    final known = _session;
    if (known != null) return known;
    late final Future<E2eSessionState> loading;
    loading = _fetch().onError<Object>((error, stack) {
      if (identical(_session, loading)) _session = null;
      Error.throwWithStackTrace(error, stack);
    });
    return _session = loading;
  }

  Future<E2eSessionState> restart() async {
    reset();
    final session = await current();
    if (session.phase == ChatEncryptionPhase.ready) await sync();
    _notify();
    return session;
  }

  Future<Uint8List> _open(_SealedKey sealed, E2eSessionState session) async {
    await checkPin(session.userId, '${sealed.senderId}', sealed.senderKey);
    final me = session.identity!;
    final context = (
      roomId: sealed.roomId,
      epoch: sealed.epoch,
      senderId: sealed.senderId,
      recipientId: session.userId,
    );
    final (:wrapped, :senderKey, roomId: _, epoch: _, senderId: _) = sealed;
    return _run(
      (box) => openRoomKey(box.me, box.wrapped, box.from, box.context),
      (me: me, wrapped: wrapped, from: senderKey, context: context),
    );
  }

  Future<Uint8List?> _stored(_Id id, E2eSessionState session) async {
    final sealed = _sealed[id];
    if (!_opened.containsKey(id) && sealed != null) {
      _opened[id] = _open(sealed, session);
    }
    final opening = _opened[id];
    if (opening == null) return null;
    try {
      return await opening;
    } catch (_) {
      if (identical(_opened[id], opening)) _opened.remove(id)?.ignore();
      return null;
    }
  }

  Future<int> _share(
    List<Map<String, dynamic>> missing,
    E2eSessionState session,
  ) async {
    final jobs = <({RoomKeyContext context, Uint8List raw, String to})>[];
    for (final item in missing) {
      final roomId = e2eInt(item['roomId']);
      final epoch = e2eInt(item['epoch']);
      final userId = e2eInt(item['userId']);
      final publicKey = e2eText(item['publicKey']);
      final raw = await _stored((roomId, epoch), session);
      if (raw == null || publicKey == null) continue;
      try {
        await checkPin(session.userId, '$userId', publicKey);
      } on EncryptionProblem {
        continue;
      }
      jobs.add((
        context: (
          roomId: roomId,
          epoch: epoch,
          senderId: session.userId,
          recipientId: userId,
        ),
        raw: raw,
        to: publicKey,
      ));
    }
    if (jobs.isEmpty) return 0;
    final me = session.identity!;
    final items = await _run((work) {
      final out = <Map<String, dynamic>>[];
      for (final job in work.jobs) {
        try {
          out.add({
            'roomId': job.context.roomId,
            'epoch': job.context.epoch,
            'userId': job.context.recipientId,
            'wrapped': sealRoomKey(job.raw, work.me, job.to, job.context),
          });
        } on DecryptException {
          continue;
        }
      }
      return out;
    }, (me: me, jobs: jobs));
    if (items.isNotEmpty) await _api.post('/shares', {'items': items});
    return items.length;
  }

  Future<void> _runSync() async {
    final session = await current();
    if (session.phase != ChatEncryptionPhase.ready) return;
    final running = _session;
    final raw = await _api.get('/sync');
    if (!identical(_session, running)) return;
    var gained = false;
    for (final item in e2eItems(raw['keys'])) {
      final id = (e2eInt(item['roomId']), e2eInt(item['epoch']));
      final wrapped = e2eText(item['wrapped']);
      final senderKey = e2eText(item['senderKey']);
      if (_sealed.containsKey(id) || wrapped == null || senderKey == null) {
        continue;
      }
      _sealed[id] = (
        roomId: id.$1,
        epoch: id.$2,
        senderId: e2eInt(item['senderId']),
        senderKey: senderKey,
        wrapped: wrapped,
      );
      gained = true;
    }
    if (gained) _notify();
    final missing = e2eItems(raw['missing']);
    final shared = await _share(missing, session);
    if (missing.length >= shareBatch && shared > 0) await _runSync();
  }

  Future<void> sync() {
    final running = _syncing;
    if (running != null) return running;
    late final Future<void> next;
    next = _runSync().whenComplete(() {
      if (identical(_syncing, next)) _syncing = null;
    });
    return _syncing = next;
  }

  Future<void> handleUpdate() async {
    _rooms.clear();
    _missedAt.clear();
    final known = _session != null;
    var session = await current();
    if (known &&
        (session.phase == ChatEncryptionPhase.off ||
            session.phase == ChatEncryptionPhase.locked)) {
      session = await restart();
    }
    if (session.phase == ChatEncryptionPhase.setup) {
      await createIdentity();
    } else {
      await sync();
    }
  }

  Future<Uint8List?> _find(_Id id, E2eSessionState session) async {
    final known = await _stored(id, session);
    if (known != null) return known;
    final missed = _missedAt[id];
    if (_syncing == null &&
        missed != null &&
        _now().difference(missed) < missingKeyRetry) {
      return null;
    }
    _missedAt[id] = _now();
    try {
      await sync();
    } catch (_) {}
    return _stored(id, session);
  }

  Future<ReadKey> keyFor(int roomId, String cipher) async {
    final session = await current();
    if (session.phase != ChatEncryptionPhase.ready) {
      return (key: null, problem: ReadProblem.locked);
    }
    final key = await _find((roomId, cipherEpoch(cipher)), session);
    return (key: key, problem: key == null ? ReadProblem.missing : null);
  }

  Future<E2eRoomState> roomState(int roomId, {bool fresh = false}) {
    final cached = _rooms[roomId];
    if (!fresh &&
        cached != null &&
        _now().difference(cached.at) < roomStateLifetime) {
      return cached.state;
    }
    final state = _fetchRoom(roomId);
    _rooms[roomId] = (at: _now(), state: state);
    return state.onError<Object>((error, stack) {
      if (identical(_rooms[roomId]?.state, state)) _rooms.remove(roomId);
      Error.throwWithStackTrace(error, stack);
    });
  }

  Future<E2eRoomState> _fetchRoom(int roomId) async {
    final raw = await _api.get('/rooms/$roomId');
    return E2eRoomState(
      supported: raw['supported'] == true,
      epoch: e2eInt(raw['epoch']),
      stale: raw['stale'] == true,
      members: [
        for (final member in e2eItems(raw['members']))
          (
            userId: e2eInt(member['userId']),
            publicKey: e2eText(member['publicKey']),
          ),
      ],
    );
  }

  Future<ActiveRoomKey> _createEpoch(
    int roomId,
    E2eRoomState state,
    E2eSessionState session,
  ) async {
    final epoch = state.epoch + 1;
    final raw = randomBytes(32);
    final recipients = <({int userId, String publicKey})>[];
    for (final (:userId, :publicKey) in state.members) {
      if (publicKey == null) continue;
      await checkPin(session.userId, '$userId', publicKey);
      recipients.add((userId: userId, publicKey: publicKey));
    }
    final me = session.identity!;

    final keys = await _run(
      (work) => [
        for (final to in work.recipients)
          {
            'userId': to.userId,
            'wrapped': sealRoomKey(work.raw, work.me, to.publicKey, (
              roomId: work.roomId,
              epoch: work.epoch,
              senderId: work.senderId,
              recipientId: to.userId,
            )),
          },
      ],
      (
        recipients: recipients,
        raw: raw,
        me: me,
        roomId: roomId,
        epoch: epoch,
        senderId: session.userId,
      ),
    );
    await _api.post('/rooms/$roomId/epochs', {'epoch': epoch, 'keys': keys});
    await _store.write(_roomKey(session.userId, roomId), '1');
    _opened[(roomId, epoch)] = Future.value(raw);
    _rooms.remove(roomId);
    return (epoch: epoch, key: raw, authorId: session.userId);
  }

  Future<ActiveRoomKey?> _active(
    int roomId, {
    required bool turnOn,
    required bool fresh,
  }) async {
    final session = await current();
    final marked =
        session.userId > 0 &&
        await _store.read(_roomKey(session.userId, roomId)) != null;
    if (session.phase == ChatEncryptionPhase.off) {
      if (marked) throw EncryptionProblem(_phaseErrors[session.phase]!);
      return null;
    }
    final state = await roomState(roomId, fresh: fresh);
    final ready = session.phase == ChatEncryptionPhase.ready;
    if (state.epoch == 0) {
      if (marked) {
        throw EncryptionProblem(_phaseErrors[ChatEncryptionPhase.off]!);
      }
      final everyoneReady = state.members.every((m) => m.publicKey != null);
      if (!state.supported || !ready || (!everyoneReady && !turnOn)) {
        return null;
      }
      return _createEpoch(roomId, state, session);
    }
    if (!ready) throw EncryptionProblem(_phaseErrors[session.phase]!);
    if (!marked) await _store.write(_roomKey(session.userId, roomId), '1');
    final key = state.stale
        ? null
        : await _find((roomId, state.epoch), session);
    return key == null
        ? _createEpoch(roomId, state, session)
        : (epoch: state.epoch, key: key, authorId: session.userId);
  }

  Future<T> withRoomKey<T>(
    int roomId,
    Future<T> Function(ActiveRoomKey? active) write, {
    bool turnOn = false,
  }) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await write(
          await _active(roomId, turnOn: turnOn, fresh: attempt > 1),
        );
      } on ServerException catch (error) {
        if (attempt >= _attempts || error.statusCode != 409) rethrow;
      }
    }
  }

  Future<void> createIdentity() {
    final previous = _identityWork;
    final work = previous.then((_) => _createIdentity());
    _identityWork = work.onError<Object>((_, _) {});
    return work;
  }

  Future<void> _createIdentity() async {
    final session = await restart();
    final companyKey = session.companyKey;
    if (session.phase != ChatEncryptionPhase.setup) return;
    final userId = session.userId;
    final own =
        await _loadIdentity(userId) ??
        await _run<Null, E2eIdentity>((_) => generateIdentity(), null);
    await _saveIdentity(userId, own);
    try {
      await _api.post('/me', {
        'publicKey': own.publicKey,
        if (companyKey != null)
          'escrow': await _run(
            (box) => sealForCompany(box.secret, box.company, box.userId),
            (secret: own.secret, company: companyKey, userId: userId),
          ),
      });
    } on ServerException catch (error) {
      if (error.statusCode != 409) rethrow;
    }
    await restart();
  }

  Future<void> adopt(E2eIdentity received) async {
    final session = await current();
    if (received.publicKey != session.publicKey) {
      throw const EncryptionProblem(
        'Получен другой ключ. Сообщите администратору',
      );
    }
    await _saveIdentity(session.userId, received);
    await restart();
  }

  Future<void> forget() async {
    final session = await current();
    await _store.delete(_identityKey(session.userId));
    await restart();
  }
}
