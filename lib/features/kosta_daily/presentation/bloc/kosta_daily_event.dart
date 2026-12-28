import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../domain/entities/chat_entities.dart';
import '../../domain/repositories/chat_repository.dart';

abstract class KostaDailyEvent extends Equatable {
  const KostaDailyEvent();

  @override
  List<Object?> get props => [];
}

class KostaDailyStarted extends KostaDailyEvent {
  const KostaDailyStarted({required this.meId, this.initialRoomId});
  final int meId;
  final int? initialRoomId;

  @override
  List<Object?> get props => [meId, initialRoomId];
}

class KostaDailyRefreshed extends KostaDailyEvent {
  const KostaDailyRefreshed();
}

class KostaDailyRoomOpened extends KostaDailyEvent {
  const KostaDailyRoomOpened(this.roomId);
  final int roomId;

  @override
  List<Object?> get props => [roomId];
}

class KostaDailyBackToList extends KostaDailyEvent {
  const KostaDailyBackToList();
}

class KostaDailyLoadOlder extends KostaDailyEvent {
  const KostaDailyLoadOlder();
}

class KostaDailyReplyStarted extends KostaDailyEvent {
  const KostaDailyReplyStarted(this.message);
  final ChatMessage message;

  @override
  List<Object?> get props => [message];
}

class KostaDailyReplyCleared extends KostaDailyEvent {
  const KostaDailyReplyCleared();
}

class KostaDailySendText extends KostaDailyEvent {
  const KostaDailySendText(this.text, {this.result});

  final String text;
  final Completer<String?>? result;

  @override
  List<Object?> get props => [text];
}

class KostaDailySendFile extends KostaDailyEvent {
  const KostaDailySendFile({
    required this.filePath,
    required this.fileName,
    this.caption,
    this.result,
  });

  final String filePath;
  final String fileName;
  final String? caption;
  final Completer<String?>? result;

  @override
  List<Object?> get props => [filePath, fileName, caption];
}

class KostaDailyToggleReaction extends KostaDailyEvent {
  const KostaDailyToggleReaction({
    required this.messageId,
    required this.emoji,
  });

  final int messageId;
  final String emoji;

  @override
  List<Object?> get props => [messageId, emoji];
}

class KostaDailyMuteRoom extends KostaDailyEvent {
  const KostaDailyMuteRoom({required this.roomId, this.minutes});

  final int roomId;
  final int? minutes;

  @override
  List<Object?> get props => [roomId, minutes];
}

class KostaDailyCreateDm extends KostaDailyEvent {
  const KostaDailyCreateDm(this.otherUserId);
  final int otherUserId;

  @override
  List<Object?> get props => [otherUserId];
}

class KostaDailyCreateGroup extends KostaDailyEvent {
  const KostaDailyCreateGroup({
    required this.title,
    required this.memberUserIds,
    this.asChannel = false,
  });

  final String title;
  final List<int> memberUserIds;
  final bool asChannel;

  @override
  List<Object?> get props => [title, memberUserIds, asChannel];
}

class KostaDailyRenameRoom extends KostaDailyEvent {
  const KostaDailyRenameRoom({required this.roomId, required this.title});

  final int roomId;
  final String title;

  @override
  List<Object?> get props => [roomId, title];
}

class KostaDailyDeleteRoom extends KostaDailyEvent {
  const KostaDailyDeleteRoom(this.roomId);
  final int roomId;

  @override
  List<Object?> get props => [roomId];
}

class KostaDailyEditMessage extends KostaDailyEvent {
  const KostaDailyEditMessage({required this.messageId, required this.body});

  final int messageId;
  final String body;

  @override
  List<Object?> get props => [messageId, body];
}

class KostaDailyDeleteMessage extends KostaDailyEvent {
  const KostaDailyDeleteMessage(this.messageId);
  final int messageId;

  @override
  List<Object?> get props => [messageId];
}

class KostaDailyPinMessage extends KostaDailyEvent {
  const KostaDailyPinMessage(this.messageId);
  final int messageId;

  @override
  List<Object?> get props => [messageId];
}

class KostaDailyUnpinMessage extends KostaDailyEvent {
  const KostaDailyUnpinMessage(this.messageId);
  final int messageId;

  @override
  List<Object?> get props => [messageId];
}

class KostaDailyLoadMembers extends KostaDailyEvent {
  const KostaDailyLoadMembers();
}

class KostaDailyLoadColleagues extends KostaDailyEvent {
  const KostaDailyLoadColleagues();
}

class KostaDailyWsInbound extends KostaDailyEvent {
  const KostaDailyWsInbound({
    required this.roomId,
    this.kind = ChatWsKind.message,
    this.message,
    this.messageId,
    this.reactions,
    this.pins,
    this.room,
    this.edited = false,
    this.deleted = false,
  });

  final int roomId;
  final ChatWsKind kind;
  final ChatMessage? message;
  final int? messageId;
  final List<ChatReaction>? reactions;
  final ChatPins? pins;
  final ChatRoom? room;
  final bool edited;
  final bool deleted;

  bool get isReactionUpdate => reactions != null && messageId != null;

  @override
  List<Object?> get props => [
    roomId,
    kind,
    message,
    messageId,
    reactions,
    pins,
    room,
    edited,
    deleted,
  ];
}

class KostaDailyCreatePoll extends KostaDailyEvent {
  const KostaDailyCreatePoll(this.poll, {this.result});

  final NewPoll poll;
  final Completer<String?>? result;

  @override
  List<Object?> get props => [poll];
}

class KostaDailyCreateChecklist extends KostaDailyEvent {
  const KostaDailyCreateChecklist(this.checklist, {this.result});

  final NewChecklist checklist;
  final Completer<String?>? result;

  @override
  List<Object?> get props => [checklist];
}

class KostaDailyVotePoll extends KostaDailyEvent {
  const KostaDailyVotePoll(this.pollId, this.optionIndex);

  final int pollId;
  final int optionIndex;

  @override
  List<Object?> get props => [pollId, optionIndex];
}

class KostaDailyClosePoll extends KostaDailyEvent {
  const KostaDailyClosePoll(this.pollId);

  final int pollId;

  @override
  List<Object?> get props => [pollId];
}

class KostaDailyToggleTask extends KostaDailyEvent {
  const KostaDailyToggleTask(this.checklistId, this.taskId);

  final int checklistId;
  final int taskId;

  @override
  List<Object?> get props => [checklistId, taskId];
}

class KostaDailyAddTask extends KostaDailyEvent {
  const KostaDailyAddTask(this.checklistId, this.text, {this.result});

  final int checklistId;
  final String text;
  final Completer<String?>? result;

  @override
  List<Object?> get props => [checklistId, text];
}

class KostaDailyRemoveTask extends KostaDailyEvent {
  const KostaDailyRemoveTask(this.checklistId, this.taskId);

  final int checklistId;
  final int taskId;

  @override
  List<Object?> get props => [checklistId, taskId];
}

class KostaDailyAddMembers extends KostaDailyEvent {
  const KostaDailyAddMembers(this.roomId, this.userIds, {this.result});

  final int roomId;
  final List<int> userIds;
  final Completer<String?>? result;

  @override
  List<Object?> get props => [roomId, userIds];
}

class KostaDailyRemoveMember extends KostaDailyEvent {
  const KostaDailyRemoveMember(this.roomId, this.userId);

  final int roomId;
  final int userId;

  @override
  List<Object?> get props => [roomId, userId];
}

class KostaDailyRevealMessage extends KostaDailyEvent {
  const KostaDailyRevealMessage(this.messageId, this.found);

  final int messageId;
  final Completer<bool> found;

  @override
  List<Object?> get props => [messageId];
}

class KostaDailyKeysChanged extends KostaDailyEvent {
  const KostaDailyKeysChanged();
}
