import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_parsers.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_socket.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_ws_decoder.dart';
import 'package:kosta_legal/features/kosta_daily/domain/chat_media.dart';
import 'package:kosta_legal/features/kosta_daily/domain/chat_timeline.dart';
import 'package:kosta_legal/features/kosta_daily/domain/chat_ui_helpers.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_repository.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_bloc.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_event.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_state.dart';

import 'support/chat_fake.dart';

Map<String, dynamic> _pollJson({List<int> voters = const [8]}) => {
  'id': 5,
  'roomId': 1,
  'authorUserId': 8,
  'messageKind': 'poll',
  'body': 'Куда едем?',
  'createdAt': '2026-12-15T10:00:00Z',
  'poll': {
    'id': 50,
    'kind': 'poll',
    'question': 'Куда едем?',
    'options': [
      {'index': 0, 'text': 'Море', 'votes': voters.length, 'voterIds': voters},
      {'index': 1, 'text': 'Горы', 'votes': 0, 'voterIds': <int>[]},
    ],
    'totalVoters': voters.length,
    'myVotes': [0],
  },
};

ChatMessage _checklist({int? doneBy}) => ChatMessage(
  id: 12,
  roomId: 1,
  authorUserId: 8,
  messageKind: 'checklist',
  body: 'Сборы',
  createdAt: DateTime.utc(2025, 1, 1, 12),
  checklist: ChatChecklist(
    id: 60,
    title: 'Сборы',
    tasks: [ChatTask(id: 1, text: 'Паспорт', completedBy: doneBy)],
    canToggle: true,
  ),
);

void main() {
  group('Правила', () {
    test('Новый опрос и викторина', () {
      final poll = NewPoll.compose(
        isQuiz: false,
        question: '  Куда? ',
        options: ['Море', ' ', 'Горы'],
        allowsMultiple: true,
        explanation: 'лишнее',
      );
      expect(poll.question, 'Куда?');
      expect(poll.options, ['Море', 'Горы']);
      expect(poll.allowsMultiple, isTrue);
      expect(poll.explanation, isNull);
      expect(poll.problem, isNull);
      final quiz = NewPoll.compose(
        isQuiz: true,
        question: 'Столица?',
        options: ['', 'Ташкент', 'Самарканд'],
        allowsMultiple: true,
        correctIndex: 1,
        explanation: ' Потому ',
      );
      expect(quiz.correctOptionIndex, 0);
      expect(quiz.allowsMultiple, isFalse);
      expect(quiz.explanation, 'Потому');
      expect(
        NewPoll.compose(
          isQuiz: true,
          question: 'Столица?',
          options: ['', 'А', 'Б'],
        ).problem,
        'Отметьте правильный ответ',
      );
      expect(
        NewPoll.compose(isQuiz: false, question: '', options: []).problem,
        'Введите вопрос',
      );
      expect(
        NewChecklist.compose(title: 'Сборы', tasks: [' ']).problem,
        'Добавьте хотя бы одну задачу',
      );
    });

    test('Свой ответ не подменяется чужим', () {
      final pushed = parseChatMessage(_pollJson());
      expect(pushed.poll!.myVotes, [0]);
      final mine = reconcileMessage(pushed, meId: 7);
      expect(mine.poll!.voted, isFalse);
      final voted = reconcileMessage(
        parseChatMessage(_pollJson(voters: [8, 7])),
        meId: 7,
      );
      expect(voted.poll!.myVotes, [0]);
    });

    test('Стикеры, GIF и подписи в списке чатов', () {
      final sticker = chatStickerPacks.first.stickers.first;
      expect(stickerGlyphOf(stickerBody(sticker.id)), sticker.glyph);
      expect(stickerGlyphOf('просто текст'), isNull);
      expect(gifUrlOf(gifBody(chatGifs.first.url)), chatGifs.first.url);
      expect(gifUrlOf(gifBody('javascript:alert(1)')), isNull);
      expect(messagePreview(_checklist()), 'Чеклист: Сборы');
      expect(
        messagePreview(parseChatMessage(_pollJson())),
        'Опрос: Куда едем?',
      );
    });

    test('Поиск смотрит в текст, автора, опросы и задачи', () {
      final poll = parseChatMessage(_pollJson());
      expect(messageMatches(poll, 'Анна', 'горы'), isTrue);
      expect(messageMatches(poll, 'Анна', 'анн'), isTrue);
      expect(messageMatches(_checklist(), '', 'паспорт'), isTrue);
      expect(messageMatches(_checklist(), '', '  '), isFalse);
      expect(messageMatches(_checklist(), '', 'виза'), isFalse);
    });

    test('Срок отключения уведомлений', () {
      final now = DateTime(2026, 12, 15, 10);
      expect(muteLabel(DateTime(2026, 12, 15, 18), now: now), 'до 18:00');
      expect(
        muteLabel(DateTime(2026, 12, 16, 9), now: now),
        'до завтра, 09:00',
      );
      expect(muteLabel(DateTime(2100), now: now), 'навсегда');
    });
  });

  group('События сервера', () {
    test('Голоса, ключи и устройства', () {
      final vote = decodeChatWsFrame({
        'type': 'poll_vote',
        'room_id': 1,
        'payload': {'message': _pollJson()},
      });
      expect(vote, isA<ChatWsMessageEvent>());
      expect((vote! as ChatWsMessageEvent).edited, isTrue);
      expect(
        decodeChatWsFrame({'type': 'e2e_updated'}),
        isA<ChatWsKeysEvent>(),
      );
      expect(
        decodeChatWsFrame({'type': 'e2e_device'}),
        isA<ChatWsDeviceEvent>(),
      );
      final updated = decodeChatWsFrame({
        'type': 'room_updated',
        'room_id': 1,
        'payload': {'title': 'x'},
      });
      expect((updated! as ChatWsRoomEvent).room, isNull);
    });
  });

  group('Экран чата', () {
    late ChatFake repository;
    late KostaDailyBloc bloc;

    setUp(() {
      repository = ChatFake();
      repository.firstRoomPage = Future.value(
        ChatMessagesPage(items: [_checklist()], hasMore: true),
      );
      bloc = KostaDailyBloc(repository: repository);
    });

    tearDown(() async {
      await bloc.close();
      await repository.events.close();
    });

    KostaDailyReady state() => bloc.state as KostaDailyReady;

    Future<void> open() async {
      final opened = bloc.stream.firstWhere(
        (s) =>
            s is KostaDailyReady && s.activeRoomId == 1 && !s.loadingMessages,
      );
      bloc.add(const KostaDailyStarted(meId: 7, initialRoomId: 1));
      await opened;
    }

    test('Задача отмечается, ошибка сообщается', () async {
      await open();
      repository.board = _checklist(doneBy: 7);
      final done = bloc.stream.firstWhere(
        (s) =>
            s is KostaDailyReady && s.messages.first.checklist?.doneCount == 1,
      );
      bloc.add(const KostaDailyToggleTask(60, 1));
      await done;
      expect(repository.calls, ['toggle:60:1']);

      repository.board = null;
      final result = Completer<String?>();
      bloc.add(KostaDailyAddTask(60, 'Виза', result: result));
      expect(await result.future, contains('failed'));
      expect(repository.calls.last, 'add:1:60:Виза');
      expect(state().messages.first.checklist!.doneCount, 1);
    });

    test('Опрос создаётся и попадает в ленту', () async {
      await open();
      repository.board = parseChatMessage({..._pollJson(), 'id': 30});
      final result = Completer<String?>();
      bloc.add(
        KostaDailyCreatePoll(
          const NewPoll(question: 'Куда едем?', options: ['а', 'б']),
          result: result,
        ),
      );
      expect(await result.future, isNull);
      expect(state().messages.map((m) => m.id), contains(30));
      expect(repository.calls, ['poll:1:Куда едем?:null']);
    });

    test('Чужой голос по сети не меняет мой', () async {
      await open();
      repository.events.add(
        ChatWsInbound(
          roomId: 1,
          message: parseChatMessage({..._pollJson(), 'id': 30}),
        ),
      );
      final next = await bloc.stream.firstWhere(
        (s) => s is KostaDailyReady && s.messages.any((m) => m.id == 30),
      );
      final poll = (next as KostaDailyReady).messages
          .firstWhere((m) => m.id == 30)
          .poll!;
      expect(poll.myVotes, isEmpty);
      expect(poll.options.first.votes, 1);
    });

    test('Старое сообщение догружается по ссылке', () async {
      await open();
      repository.olderPage = Future.value(
        ChatMessagesPage(items: [chatMessage(3)], hasMore: false),
      );
      final found = Completer<bool>();
      bloc.add(KostaDailyRevealMessage(3, found));
      expect(await found.future, isTrue);
      final missing = Completer<bool>();
      bloc.add(KostaDailyRevealMessage(2, missing));
      expect(await missing.future, isFalse);
    });

    test('Участники добавляются и исключаются', () async {
      await open();
      final result = Completer<String?>();
      bloc.add(KostaDailyAddMembers(1, const [9], result: result));
      expect(await result.future, isNull);
      expect(state().members.map((m) => m.userId), [9]);
      final excluded = bloc.stream.firstWhere(
        (s) => s is KostaDailyReady && s.members.isEmpty,
      );
      bloc.add(const KostaDailyRemoveMember(1, 9));
      await excluded;
      expect(repository.calls, ['members:1:[9]', 'exclude:1:9']);
    });

    test('Новые ключи перечитывают ленту', () async {
      await open();
      final before = repository.messageQueries.length;
      repository.firstRoomPage = Future.value(
        ChatMessagesPage(
          items: [_checklist().copyWith(body: 'открыто')],
          hasMore: false,
        ),
      );
      final reread = bloc.stream.firstWhere(
        (s) => s is KostaDailyReady && s.messages.first.body == 'открыто',
      );
      repository.events.add(
        const ChatWsInbound(roomId: 0, kind: ChatWsKind.keysChanged),
      );
      await reread;
      expect(repository.messageQueries.length, before + 1);
    });
  });
}
