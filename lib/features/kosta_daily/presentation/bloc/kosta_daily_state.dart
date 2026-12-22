import 'package:equatable/equatable.dart';

import '../../domain/entities/chat_entities.dart';

abstract class KostaDailyState extends Equatable {
  const KostaDailyState();

  @override
  List<Object?> get props => [];
}

class KostaDailyInitial extends KostaDailyState {
  const KostaDailyInitial();
}

class KostaDailyLoading extends KostaDailyState {
  const KostaDailyLoading();
}

class KostaDailyReady extends KostaDailyState {
  const KostaDailyReady({
    required this.meId,
    required this.rooms,
    required this.displayNames,
    this.activeRoomId,
    this.messages = const [],
    this.hasMore = false,
    this.loadingMessages = false,
    this.loadingOlder = false,
    this.sending = false,
    this.replyTo,
    this.pins = const ChatPins(),
    this.members = const [],
    this.colleagues = const [],
    this.errorMessage,
  });

  final int meId;
  final List<ChatRoom> rooms;
  final Map<int, String> displayNames;
  final int? activeRoomId;
  final List<ChatMessage> messages;
  final bool hasMore;
  final bool loadingMessages;
  final bool loadingOlder;
  final bool sending;
  final ChatMessage? replyTo;
  final ChatPins pins;
  final List<ChatRoomMember> members;

  final List<ChatColleague> colleagues;
  final String? errorMessage;

  bool get showingThread => activeRoomId != null;

  ChatRoom? get activeRoom {
    if (activeRoomId == null) return null;
    for (final r in rooms) {
      if (r.id == activeRoomId) return r;
    }
    return null;
  }

  String labelFor(int userId) {
    if (userId == meId) return 'Вы';
    return displayNames[userId] ?? 'Коллега';
  }

  KostaDailyReady copyWith({
    List<ChatRoom>? rooms,
    Map<int, String>? displayNames,
    int? activeRoomId,
    bool clearActiveRoom = false,
    List<ChatMessage>? messages,
    bool? hasMore,
    bool? loadingMessages,
    bool? loadingOlder,
    bool? sending,
    ChatMessage? replyTo,
    bool clearReplyTo = false,
    ChatPins? pins,
    List<ChatRoomMember>? members,
    List<ChatColleague>? colleagues,
    String? errorMessage,
    bool clearError = false,
  }) {
    return KostaDailyReady(
      meId: meId,
      rooms: rooms ?? this.rooms,
      displayNames: displayNames ?? this.displayNames,
      activeRoomId: clearActiveRoom
          ? null
          : (activeRoomId ?? this.activeRoomId),
      messages: messages ?? this.messages,
      hasMore: hasMore ?? this.hasMore,
      loadingMessages: loadingMessages ?? this.loadingMessages,
      loadingOlder: loadingOlder ?? this.loadingOlder,
      sending: sending ?? this.sending,
      replyTo: clearReplyTo ? null : (replyTo ?? this.replyTo),
      pins: pins ?? this.pins,
      members: members ?? this.members,
      colleagues: colleagues ?? this.colleagues,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    meId,
    rooms,
    displayNames,
    activeRoomId,
    messages,
    hasMore,
    loadingMessages,
    loadingOlder,
    sending,
    replyTo,
    pins,
    members,
    colleagues,
    errorMessage,
  ];
}

class KostaDailyFailure extends KostaDailyState {
  const KostaDailyFailure(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}
