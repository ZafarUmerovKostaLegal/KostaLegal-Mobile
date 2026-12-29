import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/chat_names.dart';
import '../../domain/chat_timeline.dart';
import '../../domain/entities/chat_entities.dart';
import '../../domain/repositories/chat_repository.dart';
import 'chat_thread_updates.dart';
import 'kosta_daily_event.dart';
import 'kosta_daily_state.dart';

part 'chat_board_handlers.dart';
part 'chat_composer_handlers.dart';
part 'chat_room_actions.dart';

class KostaDailyBloc extends Bloc<KostaDailyEvent, KostaDailyState> {
  KostaDailyBloc({required ChatRepository repository})
    : _repository = repository,
      _names = ChatNames(repository),
      super(const KostaDailyInitial()) {
    on<KostaDailyStarted>(_onStarted);
    on<KostaDailyRefreshed>(_onRefreshed);
    on<KostaDailyRoomOpened>(_onRoomOpened);
    on<KostaDailyBackToList>(_onBackToList);
    on<KostaDailyLoadOlder>(_onLoadOlder);
    on<KostaDailyReplyStarted>(_onReplyStarted);
    on<KostaDailyReplyCleared>(_onReplyCleared);
    on<KostaDailySendText>(_onSendText);
    on<KostaDailySendFile>(_onSendFile);
    on<KostaDailyToggleReaction>(_onToggleReaction);
    on<KostaDailyMuteRoom>(_onMuteRoom);
    on<KostaDailyCreateDm>(_onCreateDm);
    on<KostaDailyCreateGroup>(_onCreateGroup);
    on<KostaDailyRenameRoom>(_onRenameRoom);
    on<KostaDailyDeleteRoom>(_onDeleteRoom);
    on<KostaDailyEditMessage>(_onEditMessage);
    on<KostaDailyDeleteMessage>(_onDeleteMessage);
    on<KostaDailyPinMessage>(_onPinMessage);
    on<KostaDailyUnpinMessage>(_onUnpinMessage);
    on<KostaDailyLoadMembers>(_onLoadMembers);
    on<KostaDailyLoadColleagues>(_onLoadColleagues);
    on<KostaDailyCreatePoll>(_onCreatePoll);
    on<KostaDailyCreateChecklist>(_onCreateChecklist);
    on<KostaDailyVotePoll>(_onVotePoll);
    on<KostaDailyClosePoll>(_onClosePoll);
    on<KostaDailyToggleTask>(_onToggleTask);
    on<KostaDailyAddTask>(_onAddTask);
    on<KostaDailyRemoveTask>(_onRemoveTask);
    on<KostaDailyAddMembers>(_onAddMembers);
    on<KostaDailyRemoveMember>(_onRemoveMember);
    on<KostaDailyRevealMessage>(_onRevealMessage);
    on<KostaDailyKeysChanged>(_onKeysChanged);
    on<KostaDailyWsInbound>(_onWsInbound);
  }

  static const revealPages = 30;

  final ChatRepository _repository;
  final ChatNames _names;
  StreamSubscription<ChatWsInbound>? _wsSub;
  final _pageUpdates = <KostaDailyWsInbound>[];
  int _session = 0;
  int _thread = 0;
  int _refresh = 0;
  bool _closing = false;

  @override
  Future<void> close() async {
    _closing = true;
    await _wsSub?.cancel();
    return super.close();
  }

  KostaDailyReady? _ready(int session, {int? thread}) {
    final current = state;
    if (_closing ||
        session != _session ||
        (thread != null && thread != _thread)) {
      return null;
    }
    return current is KostaDailyReady ? current : null;
  }

  Future<void> _onStarted(
    KostaDailyStarted event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = ++_session;
    _thread++;
    _pageUpdates.clear();
    emit(const KostaDailyLoading());
    try {
      _wsSub ??= _repository.realtime.listen((inbound) {
        if (_closing) return;
        add(
          KostaDailyWsInbound(
            roomId: inbound.roomId,
            kind: inbound.kind,
            message: inbound.message,
            messageId: inbound.messageId,
            reactions: inbound.reactions,
            pins: inbound.pins,
            room: inbound.room,
            edited: inbound.edited,
            deleted: inbound.deleted,
          ),
        );
      }, onError: (Object _) {});
      await _repository.connectRealtime();
      final rooms = sortChatRooms(await _repository.getRooms());
      final names = await _names.lookup(meId: event.meId, rooms: rooms);
      if (_closing || session != _session) return;
      emit(
        KostaDailyReady(meId: event.meId, rooms: rooms, displayNames: names),
      );
      add(const KostaDailyLoadColleagues());

      final openId = event.initialRoomId;
      if (openId != null && rooms.any((room) => room.id == openId)) {
        add(KostaDailyRoomOpened(openId));
      }
    } catch (error) {
      if (!_closing && session == _session)
        emit(KostaDailyFailure(userErrorText(error)));
    }
  }

  Future<void> _onLoadColleagues(
    KostaDailyLoadColleagues event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    if (_ready(session) == null) return;
    try {
      final colleagues = await _repository.getColleagues();
      final latest = _ready(session);
      if (latest == null) return;
      emit(
        latest.copyWith(
          colleagues: colleagues,
          displayNames: {
            for (final c in colleagues)
              if (c.name.isNotEmpty) c.id: c.name,
            ...latest.displayNames,
          },
        ),
      );
    } catch (_) {}
  }

  Future<void> _onRefreshed(
    KostaDailyRefreshed event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final initial = _ready(session);
    if (initial == null) return;
    final refresh = ++_refresh;
    try {
      final rooms = await _repository.getRooms();
      final latest = _ready(session);
      if (latest == null || refresh != _refresh) return;
      final beforeById = {for (final room in initial.rooms) room.id: room};
      final latestById = {for (final room in latest.rooms) room.id: room};
      final refreshedRooms = rooms.map((room) {
        final before = beforeById[room.id];
        final now = latestById[room.id];
        final activityChanged = now != null && now != before;
        return room.copyWith(
          lastMessage: activityChanged ? now.lastMessage : null,
          unreadCount: room.id == latest.activeRoomId
              ? 0
              : (activityChanged ? now.unreadCount : null),
        );
      }).toList();
      final updated = latest.copyWith(
        rooms: sortChatRooms(refreshedRooms),
        clearError: true,
      );
      emit(updated);
      if (updated.colleagues.isEmpty) add(const KostaDailyLoadColleagues());
      await _resolveNames(session, updated, emit, rooms: refreshedRooms);
    } catch (error) {
      final latest = _ready(session);
      if (latest != null && refresh == _refresh) {
        emit(latest.copyWith(errorMessage: userErrorText(error)));
      }
    }
  }

  Future<void> _onRoomOpened(
    KostaDailyRoomOpened event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final current = _ready(session);
    if (current == null) return;
    final roomId = event.roomId;
    if (current.activeRoomId == roomId && current.loadingMessages) return;
    final thread = ++_thread;
    _pageUpdates.clear();
    emit(
      current.copyWith(
        activeRoomId: roomId,
        messages: const [],
        hasMore: false,
        loadingMessages: true,
        loadingOlder: false,
        sending: false,
        clearReplyTo: true,
        clearError: true,
      ),
    );

    try {
      final page = await _repository.getMessages(roomId, limit: 50);
      ChatPins pins = const ChatPins();
      try {
        pins = await _repository.getPins(roomId);
      } catch (_) {}
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      final messages = _mergePage(page, latest);
      final rooms = [
        for (final room in latest.rooms)
          room.id == roomId ? room.copyWith(unreadCount: 0) : room,
      ];
      final updated = latest.copyWith(
        rooms: rooms,
        messages: messages,
        hasMore: page.hasMore,
        loadingMessages: false,
        pins: pins,
        members: const [],
      );
      emit(updated);
      unawaited(_markRead(roomId, messages.lastOrNull?.id));
      await _resolveNames(session, updated, emit, messages: messages);
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      _pageUpdates.clear();
      emit(
        latest.copyWith(
          loadingMessages: false,
          errorMessage: userErrorText(error),
        ),
      );
    }
  }

  void _onBackToList(
    KostaDailyBackToList event,
    Emitter<KostaDailyState> emit,
  ) {
    final current = _ready(_session);
    if (current == null) return;
    _thread++;
    _pageUpdates.clear();
    emit(
      current.copyWith(
        clearActiveRoom: true,
        messages: const [],
        hasMore: false,
        loadingMessages: false,
        loadingOlder: false,
        sending: false,
        clearReplyTo: true,
        pins: const ChatPins(),
        members: const [],
        clearError: true,
      ),
    );
  }

  Future<void> _onLoadOlder(
    KostaDailyLoadOlder event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final thread = _thread;
    final current = _ready(session);
    final roomId = current?.activeRoomId;
    if (current == null ||
        roomId == null ||
        !current.hasMore ||
        current.loadingOlder ||
        current.loadingMessages ||
        current.messages.isEmpty) {
      return;
    }

    emit(current.copyWith(loadingOlder: true, clearError: true));
    try {
      final page = await _repository.getMessages(
        roomId,
        beforeId: current.messages.first.id,
        limit: 50,
      );
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      final messages = _mergePage(page, latest);
      final updated = latest.copyWith(
        messages: messages,
        hasMore: page.hasMore,
        loadingOlder: false,
      );
      emit(updated);
      await _resolveNames(session, updated, emit, messages: messages);
    } catch (error) {
      final latest = _ready(session, thread: thread);
      if (latest == null) return;
      _pageUpdates.clear();
      emit(
        latest.copyWith(
          loadingOlder: false,
          errorMessage: userErrorText(error),
        ),
      );
    }
  }

  List<ChatMessage> _mergePage(ChatMessagesPage page, KostaDailyReady latest) {
    var pageMessages = page.items;
    for (final event in _pageUpdates) {
      pageMessages = applyThreadInbound(pageMessages, event, meId: latest.meId);
    }
    _pageUpdates.clear();
    return mergeMessagesSorted(pageMessages, latest.messages);
  }

  Future<void> _onWsInbound(
    KostaDailyWsInbound event,
    Emitter<KostaDailyState> emit,
  ) async {
    final session = _session;
    final current = _ready(session);
    if (current == null) return;
    if (event.kind == ChatWsKind.membersChanged &&
        current.activeRoomId == event.roomId) {
      add(const KostaDailyLoadMembers());
    }
    if (event.kind == ChatWsKind.keysChanged) {
      add(const KostaDailyKeysChanged());
      return;
    }
    if (event.kind == ChatWsKind.membersChanged ||
        (event.kind == ChatWsKind.roomUpdated && event.room == null)) {
      add(const KostaDailyRefreshed());
    }
    final isActive = current.activeRoomId == event.roomId;
    if (isActive &&
        (current.loadingMessages || current.loadingOlder) &&
        (event.kind == ChatWsKind.message ||
            event.kind == ChatWsKind.reaction)) {
      _pageUpdates.add(event);
    }
    final updated = applyChatInbound(current, event);
    emit(updated);
    final message = event.message;
    if (message == null ||
        event.isReactionUpdate ||
        event.deleted ||
        message.isDeleted) {
      return;
    }
    if (isActive && !event.edited && !current.loadingMessages) {
      unawaited(_markRead(event.roomId, updated.messages.lastOrNull?.id));
    }
    await _resolveNames(session, updated, emit, messages: [message]);
  }

  Future<void> _resolveNames(
    int session,
    KostaDailyReady snapshot,
    Emitter<KostaDailyState> emit, {
    Iterable<ChatRoom> rooms = const [],
    Iterable<ChatMessage> messages = const [],
  }) async {
    final names = await _names.lookup(
      meId: snapshot.meId,
      rooms: rooms,
      messages: messages,
      known: snapshot.displayNames,
    );
    final latest = _ready(session);
    if (latest != null && names.isNotEmpty) {
      emit(latest.copyWith(displayNames: {...names, ...latest.displayNames}));
    }
  }

  Future<void> _markRead(int roomId, int? messageId) async {
    try {
      await _repository.markRead(roomId, messageId: messageId);
    } catch (_) {}
  }
}
