part of 'kosta_daily_bloc.dart';

extension _ChatRoomActions on KostaDailyBloc {
  Future<void> _onMuteRoom(
    KostaDailyMuteRoom event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final current = _ready(session);
    if (current == null) return;
    try {
      final mutedUntil = await _repository.muteRoom(
        event.roomId,
        minutes: event.minutes,
      );
      final latest = _ready(session);
      if (latest == null) return;
      emit(
        latest.copyWith(
          rooms: [
            for (final room in latest.rooms)
              if (room.id == event.roomId)
                room.copyWith(
                  mutedUntil: mutedUntil,
                  clearMutedUntil: mutedUntil == null,
                )
              else
                room,
          ],
          clearError: true,
        ),
      );
    } catch (error) {
      final latest = _ready(session);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onCreateDm(
    KostaDailyCreateDm event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final current = _ready(session);
    if (current == null) return;
    try {
      final room = await _repository.createDm(event.otherUserId);
      final latest = _ready(session);
      if (latest == null) return;
      final rooms = sortChatRooms([
        room,
        for (final r in latest.rooms)
          if (r.id != room.id) r,
      ]);
      emit(latest.copyWith(rooms: rooms, clearError: true));
      add(KostaDailyRoomOpened(room.id));
    } catch (error) {
      final latest = _ready(session);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onCreateGroup(
    KostaDailyCreateGroup event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final current = _ready(session);
    if (current == null) return;
    final title = event.title.trim();
    if (title.isEmpty) {
      emit(current.copyWith(errorMessage: 'Укажите название'));
      return;
    }
    try {
      final room = event.asChannel
          ? await _repository.createChannel(
              title: title,
              memberUserIds: event.memberUserIds,
            )
          : await _repository.createGroup(
              title: title,
              memberUserIds: event.memberUserIds,
            );
      final latest = _ready(session);
      if (latest == null) return;
      emit(
        latest.copyWith(
          rooms: sortChatRooms([
            room,
            for (final r in latest.rooms)
              if (r.id != room.id) r,
          ]),
          clearError: true,
        ),
      );
      add(KostaDailyRoomOpened(room.id));
    } catch (error) {
      final latest = _ready(session);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onRenameRoom(
    KostaDailyRenameRoom event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    try {
      final room = await _repository.patchRoom(
        event.roomId,
        title: event.title.trim(),
      );
      final latest = _ready(session);
      if (latest == null) return;
      emit(
        latest.copyWith(
          rooms: [
            for (final r in latest.rooms)
              if (r.id == room.id) room else r,
          ],
          clearError: true,
        ),
      );
    } catch (error) {
      final latest = _ready(session);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onDeleteRoom(
    KostaDailyDeleteRoom event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    try {
      await _repository.deleteRoom(event.roomId);
      final latest = _ready(session);
      if (latest == null) return;
      final clearActive = latest.activeRoomId == event.roomId;
      emit(
        latest.copyWith(
          rooms: [
            for (final r in latest.rooms)
              if (r.id != event.roomId) r,
          ],
          clearActiveRoom: clearActive,
          messages: clearActive ? const [] : null,
          pins: clearActive ? const ChatPins() : null,
          clearError: true,
        ),
      );
    } catch (error) {
      final latest = _ready(session);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onEditMessage(
    KostaDailyEditMessage event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    final body = event.body.trim();
    final roomId = _ready(session)?.activeRoomId;
    if (body.isEmpty || roomId == null) return;
    try {
      final message = await _repository.patchMessage(
        roomId,
        event.messageId,
        body: body,
      );
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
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
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onDeleteMessage(
    KostaDailyDeleteMessage event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    try {
      final message = await _repository.deleteMessage(event.messageId);
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      emit(
        latest.copyWith(
          messages: updateChatMessage(
            latest.messages,
            message.id,
            (_) => message.copyWith(isDeleted: true),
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

  Future<void> _onPinMessage(
    KostaDailyPinMessage event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    final roomId = _ready(session)?.activeRoomId;
    if (roomId == null) return;
    try {
      final pins = await _repository.pinMessage(roomId, event.messageId);
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      emit(latest.copyWith(pins: pins, clearError: true));
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onUnpinMessage(
    KostaDailyUnpinMessage event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    final roomId = _ready(session)?.activeRoomId;
    if (roomId == null) return;
    try {
      final pins = await _repository.unpinMessage(roomId, event.messageId);
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      emit(latest.copyWith(pins: pins, clearError: true));
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }

  Future<void> _onLoadMembers(
    KostaDailyLoadMembers event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final roomId = _ready(session)?.activeRoomId;
    if (roomId == null) return;
    try {
      final members = await _repository.getMembers(roomId);
      final latest = _ready(session);
      if (latest == null) return;
      emit(latest.copyWith(members: members, clearError: true));
      await _resolveNames(session, latest, emit, messages: const []);
      final names = await _names.lookup(
        meId: latest.meId,
        known: latest.displayNames,
        messages: [
          for (final m in members)
            ChatMessage(
              id: -m.userId,
              roomId: roomId,
              authorUserId: m.userId,
              messageKind: 'text',
              body: '',
              createdAt: null,
            ),
        ],
      );
      final after = _ready(session);
      if (after != null && names.isNotEmpty) {
        emit(after.copyWith(displayNames: {...after.displayNames, ...names}));
      }
    } catch (error) {
      final latest = _ready(session);
      if (latest != null)
        emit(latest.copyWith(errorMessage: userErrorText(error)));
    }
  }
}
