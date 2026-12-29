part of 'kosta_daily_bloc.dart';

extension _ChatComposerHandlers on KostaDailyBloc {
  void _onReplyStarted(
    KostaDailyReplyStarted event,
    Emitter<KostaDailyState> emit,
  ) {
    final current = _ready(_session);
    if (current == null ||
        current.activeRoomId == null ||
        event.message.isDeleted) {
      return;
    }
    emit(current.copyWith(replyTo: event.message, clearError: true));
  }

  void _onReplyCleared(
    KostaDailyReplyCleared event,
    Emitter<KostaDailyState> emit,
  ) {
    final current = _ready(_session);
    if (current != null) emit(current.copyWith(clearReplyTo: true));
  }

  Future<void> _onSendText(
    KostaDailySendText event,
    Emitter<KostaDailyState> emit,
  ) async {
    final text = event.text.trim();
    if (text.isEmpty) return;
    await _reporting(
      event.result,
      () => _send(
        emit,
        (roomId, replyId) => _repository.sendMessage(
          roomId,
          body: text,
          replyToMessageId: replyId,
        ),
      ),
    );
  }

  Future<void> _onSendFile(
    KostaDailySendFile event,
    Emitter<KostaDailyState> emit,
  ) {
    final caption = event.caption?.trim();
    return _reporting(
      event.result,
      () => _send(
        emit,
        (roomId, replyId) => _repository.uploadMessage(
          roomId,
          filePath: event.filePath,
          fileName: event.fileName,
          body: (caption == null || caption.isEmpty) ? null : caption,
          replyToMessageId: replyId,
        ),
      ),
    );
  }

  Future<String?> _send(
    Emitter<KostaDailyState> emit,
    Future<ChatMessage> Function(int roomId, int? replyId) post,
  ) async {
    final session = _session;
    final thread = _thread;
    final current = _ready(session);
    final roomId = current?.activeRoomId;
    if (current == null || roomId == null) return 'Чат закрыт';
    if (current.sending) return 'Дождитесь отправки предыдущего сообщения';
    if (current.activeRoom?.canPost == false) {
      const problem = 'Нет прав на отправку в этот чат';
      emit(current.copyWith(errorMessage: problem));
      return problem;
    }

    final replyId = current.replyTo?.id;
    emit(current.copyWith(sending: true, clearError: true));
    try {
      final message = await post(roomId, replyId);
      final latest = _ready(session);
      if (latest == null) return null;
      final active = latest.activeRoomId == roomId;
      final sameThread = thread == _thread;
      final rooms = [
        for (final room in latest.rooms)
          if (room.id == roomId)
            updateRoomActivity(
              room,
              message,
              isActive: active,
              countAsUnread: false,
            )
          else
            room,
      ];
      emit(
        latest.copyWith(
          messages: active
              ? mergeMessagesSorted(latest.messages, [message])
              : null,
          rooms: sortChatRooms(rooms),
          sending: sameThread ? false : null,
          clearReplyTo: sameThread && latest.replyTo?.id == replyId,
        ),
      );
      if (active) unawaited(_markRead(roomId, message.id));
      return null;
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest != null) {
        emit(
          latest.copyWith(sending: false, errorMessage: userErrorText(error)),
        );
      }
      return userErrorText(error);
    }
  }

  Future<void> _onToggleReaction(
    KostaDailyToggleReaction event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    if (_ready(session)?.activeRoomId == null) return;
    try {
      final reactions = await _repository.toggleReaction(
        event.messageId,
        event.emoji,
      );
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      emit(
        latest.copyWith(
          messages: updateChatMessage(
            latest.messages,
            event.messageId,
            (message) => message.copyWith(reactions: reactions),
          ),
          clearError: true,
        ),
      );
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }
}
