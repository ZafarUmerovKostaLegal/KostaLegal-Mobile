import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_repository.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_bloc.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_event.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_state.dart';

import 'support/chat_fake.dart';

void main() {
  late ChatFake repository;
  late KostaDailyBloc bloc;

  setUp(() {
    repository = ChatFake();
    bloc = KostaDailyBloc(repository: repository);
  });

  tearDown(() async {
    if (!bloc.isClosed) await bloc.close();
    await repository.events.close();
  });

  Future<KostaDailyReady> ready(bool Function(KostaDailyReady) predicate) =>
      bloc.stream
          .where((event) => event is KostaDailyReady)
          .cast<KostaDailyReady>()
          .firstWhere(predicate);

  Future<KostaDailyReady> openFirstRoom() {
    final opened = ready(
      (state) => state.activeRoomId == 1 && !state.loadingMessages,
    );
    bloc.add(const KostaDailyStarted(meId: 7, initialRoomId: 1));
    return opened;
  }

  test(
    'deep links into a room, reads history and sends a trimmed reply',
    () async {
      final opened = await openFirstRoom();
      expect(opened.activeRoom?.unreadCount, 0);
      expect(opened.messages.single.id, 12);
      expect(opened.labelFor(8), 'Анна');
      expect(repository.reads, [(1, 12)]);

      final replying = ready((state) => state.replyTo != null);
      bloc.add(KostaDailyReplyStarted(opened.messages.single));
      await replying;
      final sent = ready(
        (state) => !state.sending && state.messages.length == 2,
      );
      bloc.add(const KostaDailySendText('  Ответ  '));
      final after = await sent;

      expect(repository.posts, [(1, 'Ответ', 12)]);
      expect(after.replyTo, isNull);
      expect(after.messages.map((message) => message.id), [12, 14]);
      expect(after.activeRoom?.lastMessage?.id, 14);
      expect(repository.reads, [(1, 12), (1, 14)]);
      expect(repository.connected, 1);
      await bloc.close();
      expect(repository.disconnected, 0);
    },
  );

  test('send failure keeps the reply and a retry is not blocked', () async {
    final opened = await openFirstRoom();
    final replying = ready((state) => state.replyTo != null);
    bloc.add(KostaDailyReplyStarted(opened.messages.single));
    await replying;

    repository.failSend = true;
    final failed = ready((state) => state.errorMessage != null);
    bloc.add(
      const KostaDailySendFile(
        filePath: 'image.png',
        fileName: 'image.png',
        caption: '  ',
      ),
    );
    final afterError = await failed;
    expect(afterError.errorMessage, contains('send failed'));
    expect(afterError.sending, isFalse);
    expect(afterError.replyTo?.id, 12);

    repository.failSend = false;
    repository.failRead = true;
    final posted = ready(
      (state) => state.messages.any((message) => message.id == 14),
    );
    bloc.add(
      const KostaDailySendFile(
        filePath: 'image.png',
        fileName: 'image.png',
        caption: '  файл  ',
      ),
    );
    final afterRetry = await posted;
    expect(repository.uploads, [
      (1, 'image.png', 'image.png', null, 12),
      (1, 'image.png', 'image.png', 'файл', 12),
    ]);
    expect(afterRetry.errorMessage, isNull);
    expect(afterRetry.replyTo, isNull);
  });

  test(
    'late room and pagination completions cannot reopen a closed thread',
    () async {
      final pendingOpen = Completer<ChatMessagesPage>();
      repository.firstRoomPage = pendingOpen.future;
      final firstLoading = ready(
        (state) => state.activeRoomId == 1 && state.loadingMessages,
      );
      bloc.add(const KostaDailyStarted(meId: 7, initialRoomId: 1));
      await firstLoading;

      final secondOpened = ready(
        (state) => state.activeRoomId == 2 && !state.loadingMessages,
      );
      bloc.add(const KostaDailyRoomOpened(2));
      await secondOpened;
      pendingOpen.complete(
        ChatMessagesPage(items: [chatMessage(12)], hasMore: true),
      );

      final pendingOlder = Completer<ChatMessagesPage>();
      repository.olderPage = pendingOlder.future;
      final loadingOlder = ready((state) => state.loadingOlder);
      bloc.add(const KostaDailyLoadOlder());
      await loadingOlder;
      final back = ready((state) => state.activeRoomId == null);
      bloc.add(const KostaDailyBackToList());
      expect((await back).loadingOlder, isFalse);
      pendingOlder.completeError(StateError('stale pagination'));
      await Future<void>(() {});
      final latest = bloc.state as KostaDailyReady;
      expect(latest.activeRoomId, isNull);
      expect(latest.messages, isEmpty);
      expect(latest.errorMessage, isNull);
      expect(repository.reads, [(2, 22)]);
    },
  );

  test(
    'merges realtime inserts and reactions with in-flight history',
    () async {
      final pending = Completer<ChatMessagesPage>();
      repository.firstRoomPage = pending.future;
      final loading = ready((state) => state.loadingMessages);
      bloc.add(const KostaDailyStarted(meId: 7, initialRoomId: 1));
      await loading;

      const reaction = ChatReaction(emoji: '👍', count: 1, userIds: [8]);
      repository.events.add(
        const ChatWsInbound(roomId: 1, messageId: 12, reactions: [reaction]),
      );
      final inbound = ready((state) => state.messages.any((m) => m.id == 13));
      repository.events.add(ChatWsInbound(roomId: 1, message: chatMessage(13)));
      await inbound;
      final opened = ready(
        (state) => !state.loadingMessages && state.activeRoomId == 1,
      );
      pending.complete(
        ChatMessagesPage(items: [chatMessage(12)], hasMore: true),
      );
      final afterOpen = await opened;
      expect(afterOpen.messages.map((m) => m.id), [12, 13]);
      expect(afterOpen.messages.first.reactions, [reaction]);
      expect(repository.reads, [(1, 13)]);

      final gettingOlder = ready((state) => state.loadingOlder);
      final nextPage = Completer<ChatMessagesPage>();
      repository.olderPage = nextPage.future;
      bloc.add(const KostaDailyLoadOlder());
      await gettingOlder;
      expect(repository.messageQueries.last, (1, 12));
      final paged = ready(
        (state) => !state.loadingOlder && state.messages.length == 3,
      );
      nextPage.complete(
        ChatMessagesPage(
          items: [chatMessage(11), chatMessage(12)],
          hasMore: false,
        ),
      );
      final afterPaging = await paged;
      expect(afterPaging.messages.map((m) => m.id), [11, 12, 13]);
      expect(afterPaging.messages[1].reactions, [reaction]);
      expect(afterPaging.hasMore, isFalse);
    },
  );

  test(
    'room-fetch failure can retry without a duplicate stream listener',
    () async {
      repository.failRooms = true;
      final failed = bloc.stream
          .where((state) => state is KostaDailyFailure)
          .first;
      bloc.add(const KostaDailyStarted(meId: 7));
      expect(
        (await failed as KostaDailyFailure).message,
        contains('rooms failed'),
      );

      repository.failRooms = false;
      repository.failNames = true;
      final opened = await openFirstRoom();
      expect(opened.labelFor(8), 'Коллега');
      final update = ready(
        (state) =>
            state.rooms.any((room) => room.id == 2 && room.unreadCount == 1),
      );
      repository.events.add(
        ChatWsInbound(roomId: 2, message: chatMessage(23, roomId: 2)),
      );
      await update;
      await Future<void>(() {});
      expect(
        (bloc.state as KostaDailyReady).rooms
            .singleWhere((room) => room.id == 2)
            .unreadCount,
        1,
      );
    },
  );
}
