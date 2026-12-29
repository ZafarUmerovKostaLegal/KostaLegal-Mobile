part of 'kosta_daily_bloc.dart';

extension _ChatBoardHandlers on KostaDailyBloc {
  Future<void> _onCreatePoll(
    KostaDailyCreatePoll event,
    Emitter<KostaDailyState> emit,
  ) => _reporting(
    event.result,
    () => _send(
      emit,
      (roomId, replyId) =>
          _repository.createPoll(roomId, event.poll, replyToMessageId: replyId),
    ),
  );

  Future<void> _onCreateChecklist(
    KostaDailyCreateChecklist event,
    Emitter<KostaDailyState> emit,
  ) => _reporting(
    event.result,
    () => _send(
      emit,
      (roomId, _) => _repository.createChecklist(roomId, event.checklist),
    ),
  );

  Future<void> _onVotePoll(
    KostaDailyVotePoll event,
    Emitter<KostaDailyState> emit,
  ) => _updateMessage(
    emit,
    (_) => _repository.votePoll(event.pollId, event.optionIndex),
  );

  Future<void> _onClosePoll(
    KostaDailyClosePoll event,
    Emitter<KostaDailyState> emit,
  ) => _updateMessage(emit, (_) => _repository.closePoll(event.pollId));

  Future<void> _onToggleTask(
    KostaDailyToggleTask event,
    Emitter<KostaDailyState> emit,
  ) => _updateMessage(
    emit,
    (_) => _repository.toggleTask(event.checklistId, event.taskId),
  );

  Future<void> _onAddTask(
    KostaDailyAddTask event,
    Emitter<KostaDailyState> emit,
  ) => _reporting(
    event.result,
    () => _updateMessage(
      emit,
      (roomId) => _repository.addTask(roomId, event.checklistId, event.text),
    ),
  );

  Future<void> _onRemoveTask(
    KostaDailyRemoveTask event,
    Emitter<KostaDailyState> emit,
  ) => _updateMessage(
    emit,
    (_) => _repository.removeTask(event.checklistId, event.taskId),
  );

  Future<void> _reporting(
    Completer<String?>? result,
    Future<String?> Function() run,
  ) async {
    String? problem;
    try {
      problem = await run();
    } finally {
      if (result != null && !result.isCompleted) result.complete(problem);
    }
  }

  Future<String?> _updateMessage(
    Emitter<KostaDailyState> emit,
    Future<ChatMessage> Function(int roomId) change,
  ) async {
    final session = _session;
    final thread = _thread;
    final roomId = _ready(session)?.activeRoomId;
    if (roomId == null) return 'Чат закрыт';
    try {
      final message = await change(roomId);
      final latest = _ready(session, thread: thread);
      if (latest != null) {
        emit(
          latest.copyWith(
            messages: updateChatMessage(
              latest.messages,
              message.id,
              (previous) => keepMessageDetails(message, previous),
            ),
            clearError: true,
          ),
        );
      }
      return null;
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
      return userErrorText(error);
    }
  }

  Future<void> _onAddMembers(
    KostaDailyAddMembers event,
    Emitter<KostaDailyState> emit,
  ) => _reporting(
    event.result,
    () => _changeMembers(
      emit,
      event.roomId,
      () => _repository.addMembers(event.roomId, event.userIds),
    ),
  );

  Future<void> _onRemoveMember(
    KostaDailyRemoveMember event,
    Emitter<KostaDailyState> emit,
  ) => _changeMembers(
    emit,
    event.roomId,
    () => _repository.removeMember(event.roomId, event.userId),
  );

  Future<String?> _changeMembers(
    Emitter<KostaDailyState> emit,
    int roomId,
    Future<List<ChatRoomMember>> Function() change,
  ) async {
    final session = _session;
    try {
      final members = await change();
      final latest = _ready(session);
      if (latest != null && latest.activeRoomId == roomId) {
        emit(latest.copyWith(members: members, clearError: true));
      }
      return null;
    } catch (error) {
      final latest = _ready(session);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
      return userErrorText(error);
    }
  }

  Future<void> _onRevealMessage(
    KostaDailyRevealMessage event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    var found = false;
    try {
      for (var step = 0; step <= KostaDailyBloc.revealPages; step++) {
        final current = _ready(session, thread: thread);
        final roomId = current?.activeRoomId;
        if (current == null || roomId == null) return;
        found = current.messages.any((m) => m.id == event.messageId);
        if (found || !current.hasMore || current.messages.isEmpty) return;
        final page = await _repository.getMessages(
          roomId,
          beforeId: current.messages.first.id,
          limit: 100,
        );
        final latest = _ready(session, thread: thread);
        if (latest == null) return;
        emit(
          latest.copyWith(
            messages: mergeMessagesSorted(page.items, latest.messages),
            hasMore: page.hasMore && page.items.isNotEmpty,
          ),
        );
      }
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    } finally {
      if (!event.found.isCompleted) event.found.complete(found);
    }
  }

  Future<void> _onKeysChanged(
    KostaDailyKeysChanged event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    add(const KostaDailyRefreshed());
    final roomId = _ready(session)?.activeRoomId;
    if (roomId == null) return;
    try {
      final page = await _repository.getMessages(roomId, limit: 50);
      final pins = await _repository.getPins(roomId);
      final latest = _ready(session, thread: thread);
      if (latest == null || latest.loadingMessages) return;
      final oldest = page.items.firstOrNull?.id;
      emit(
        latest.copyWith(
          messages: mergeMessagesSorted([
            for (final message in latest.messages)
              if (message.cipher == null ||
                  (oldest != null && message.id >= oldest))
                message,
          ], page.items),
          hasMore: page.hasMore,
          pins: pins,
        ),
      );
    } catch (_) {}
  }
}
