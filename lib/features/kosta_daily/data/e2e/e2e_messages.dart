import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/entities/chat_encryption.dart';
import '../../domain/entities/chat_entities.dart';
import 'e2e_crypto.dart';
import 'e2e_session.dart';

const _damaged = 'Сообщение повреждено';
const _problemText = {
  ReadProblem.locked: 'Подтвердите это устройство, чтобы прочитать',
  ReadProblem.missing:
      'Ключ ещё не получен. Он придёт, когда кто-то из участников откроет чат',
};
const _previewLength = 140;

final _blockedFile = RegExp(
  r'\.(s?html?|xhtml|svgz?|xml|xsl|xsd|m?js|css|php|phtml|aspx?|jsp|cgi|hta|'
  r'wsf|vbs|ps1|bat|cmd|sh|exe|dll|jar|war|scr)$',
  caseSensitive: false,
);

typedef _Opened = ({Map<String, dynamic>? content, String problem});

typedef _SealedFile = ({int roomId, int authorId, String cipher, String hash});

typedef SealedUpload = ({String cipher, String path});

String? _text(dynamic value) => value is String ? value : null;

Map<String, dynamic>? _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;

class E2eMessages {
  E2eMessages(this._session);

  final E2eSession _session;
  final _files = <int, _SealedFile>{};

  Future<_Opened> _openBody(int roomId, int authorId, String cipher) async {
    try {
      final (:key, :problem) = await _session.keyFor(roomId, cipher);
      if (key == null) return (content: null, problem: _problemText[problem]!);
      final plain = openText(
        key,
        cipher,
        bodyContext(roomId, cipherEpoch(cipher), authorId, SealedKind.message),
      );
      return (
        content: Map<String, dynamic>.from(jsonDecode(plain) as Map),
        problem: '',
      );
    } catch (_) {
      return (content: null, problem: _damaged);
    }
  }

  String _preview(Map<String, dynamic> content) => [
    _text(content['text']),
    _text(_map(content['poll'])?['question']),
    _text(content['checklist']),
    _text(_map(content['file'])?['name']),
  ].firstWhere((text) => text != null && text.isNotEmpty, orElse: () => '')!;

  Future<ChatTask> _openTask(int roomId, ChatTask task) async {
    final cipher = task.cipher;
    if (cipher == null) return task;
    String text;
    try {
      final (:key, :problem) = await _session.keyFor(roomId, cipher);
      text = key == null
          ? _problemText[problem]!
          : openText(
              key,
              cipher,
              bodyContext(roomId, cipherEpoch(cipher), 0, SealedKind.task),
            );
    } catch (_) {
      text = _damaged;
    }
    return ChatTask(
      id: task.id,
      text: text,
      cipher: cipher,
      completedBy: task.completedBy,
    );
  }

  ChatAttachment _openAttachment(
    ChatMessage message,
    ChatAttachment attachment,
    Map<String, dynamic> file,
  ) {
    _files[attachment.id] = (
      roomId: message.roomId,
      authorId: message.authorUserId,
      cipher: message.cipher!,
      hash: _text(file['hash']) ?? '',
    );
    final size = file['size'];
    return ChatAttachment(
      id: attachment.id,
      fileName: _text(file['name']) ?? 'Файл',
      contentType: _text(file['type']) ?? 'application/octet-stream',
      sizeBytes: size is num ? size.toInt() : attachment.sizeBytes,
    );
  }

  Future<ChatMessage> open(ChatMessage message) async {
    final reply = message.replyTo;
    final replyCipher = reply?.cipher;
    var next = message;
    if (reply != null && replyCipher != null) {
      final (:content, :problem) = await _openBody(
        message.roomId,
        reply.authorUserId,
        replyCipher,
      );
      final preview = content == null ? problem : _preview(content);
      next = next.copyWith(
        replyTo: reply.copyWith(body: preview.isEmpty ? 'Файл' : preview),
      );
    }
    final cipher = message.cipher;
    if (cipher == null) return next;
    final (:content, :problem) = await _openBody(
      message.roomId,
      message.authorUserId,
      cipher,
    );
    if (content == null) {
      return next.copyWith(
        body: problem,
        attachments: const [],
        poll: message.poll?.reveal(question: problem),
        checklist: message.checklist?.reveal(title: problem),
      );
    }
    final poll = _map(content['poll']);
    final title = _text(content['checklist']);
    final file = _map(content['file']);
    final options = poll?['options'];
    final checklist = message.checklist;
    return next.copyWith(
      body: _text(content['text']) ?? _text(poll?['question']) ?? title ?? '',
      attachments: file == null
          ? const []
          : [
              for (final attachment in message.attachments.take(1))
                _openAttachment(message, attachment, file),
            ],
      poll: poll == null
          ? null
          : message.poll?.reveal(
              question: _text(poll['question']) ?? '',
              options: [
                if (options is List)
                  for (final option in options) '$option',
              ],
              explanation: _text(poll['explanation']),
            ),
      checklist: checklist?.reveal(
        title: title ?? checklist.title,
        tasks: await Future.wait([
          for (final task in checklist.tasks) _openTask(message.roomId, task),
        ]),
      ),
    );
  }

  Future<List<ChatMessage>> openAll(List<ChatMessage> messages) =>
      Future.wait(messages.map(open));

  Future<ChatRoom> openRoom(ChatRoom room) async {
    final last = room.lastMessage;
    return last == null ? room : room.copyWith(lastMessage: await open(last));
  }

  Future<ChatPins> openPins(int roomId, ChatPins pins) async {
    Future<ChatPinnedMessage> openPin(ChatPinnedMessage pin) async {
      final cipher = pin.cipher;
      if (cipher == null) return pin;
      final (:content, :problem) = await _openBody(
        roomId,
        pin.authorUserId,
        cipher,
      );
      if (content == null) return pin.copyWith(preview: problem);
      final text = _preview(content).replaceAll(RegExp(r'\s+'), ' ');
      final runes = text.runes;
      return pin.copyWith(
        preview: runes.length <= _previewLength
            ? text
            : String.fromCharCodes(runes.take(_previewLength)),
      );
    }

    return ChatPins(
      items: await Future.wait(pins.items.map(openPin)),
      canPin: pins.canPin,
    );
  }

  String _seal(ActiveRoomKey active, int roomId, Map<String, dynamic> body) =>
      sealText(
        active.key,
        active.epoch,
        jsonEncode(body),
        bodyContext(roomId, active.epoch, active.authorId, SealedKind.message),
      );

  String sealMessage(ActiveRoomKey active, int roomId, String text) =>
      _seal(active, roomId, {'text': text});

  String sealPoll(ActiveRoomKey active, int roomId, NewPoll poll) =>
      _seal(active, roomId, {
        'poll': {
          'question': poll.question,
          'options': poll.options,
          'explanation': ?poll.explanation,
        },
      });

  String sealChecklist(ActiveRoomKey active, int roomId, String title) =>
      _seal(active, roomId, {'checklist': title});

  String sealTask(ActiveRoomKey active, int roomId, String text) => sealText(
    active.key,
    active.epoch,
    text,
    bodyContext(roomId, active.epoch, 0, SealedKind.task),
  );

  Future<SealedUpload> sealFile(
    ActiveRoomKey active,
    int roomId, {
    required String path,
    required String name,
    required String type,
    required String caption,
  }) async {
    if (_blockedFile.hasMatch(name)) {
      throw const EncryptionProblem('Файлы этого типа отправлять нельзя');
    }
    final folder = await Directory.systemTemp.createTemp('kosta-daily-');
    final target = '${folder.path}/encrypted.bin';
    final (key: key, epoch: epoch, authorId: authorId) = active;
    try {
      final (size, hash) = await _session.run(_sealToFile, (
        source: path,
        target: target,
        key: key,
        context: bodyContext(roomId, epoch, authorId, SealedKind.file),
      ));
      return (
        path: target,
        cipher: _seal(active, roomId, {
          'text': ?(caption.isEmpty ? null : caption),
          'file': {'name': name, 'type': type, 'size': size, 'hash': hash},
        }),
      );
    } catch (_) {
      await dropUpload(target);
      rethrow;
    }
  }

  Future<void> dropUpload(String path) async {
    try {
      await File(path).parent.delete(recursive: true);
    } on FileSystemException {
      return;
    }
  }

  Future<Uint8List> openFile(int attachmentId, Uint8List bytes) async {
    final sealed = _files[attachmentId];
    if (sealed == null) return bytes;
    final (:key, :problem) = await _session.keyFor(
      sealed.roomId,
      sealed.cipher,
    );
    if (key == null) throw EncryptionProblem(_problemText[problem]!);
    final context = bodyContext(
      sealed.roomId,
      cipherEpoch(sealed.cipher),
      sealed.authorId,
      SealedKind.file,
    );
    final hash = sealed.hash;
    try {
      return await _session.run(_openChecked, (
        bytes: bytes,
        key: key,
        context: context,
        hash: hash,
      ));
    } on DecryptException {
      throw const EncryptionProblem('Файл на сервере подменён или повреждён');
    }
  }
}

Uint8List _openChecked(
  ({Uint8List bytes, Uint8List key, String context, String hash}) file,
) {
  if (sha256Base64(file.bytes) != file.hash) throw const DecryptException();
  return decryptBytes(file.key, file.bytes, file.context);
}

(int, String) _sealToFile(
  ({String source, String target, Uint8List key, String context}) file,
) {
  final plain = File(file.source).readAsBytesSync();
  final sealed = encryptBytes(file.key, plain, file.context);
  File(file.target).writeAsBytesSync(sealed, flush: true);
  return (plain.length, sha256Base64(sealed));
}
