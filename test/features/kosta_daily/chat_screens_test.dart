import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/files/file_view.dart';
import 'package:kosta_legal/features/kosta_daily/domain/chat_media.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_encryption.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_repository.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_bloc.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_event.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_state.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/core/router/app_router.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/core/theme/app_theme.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/features/chat/chat_info_panel.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/features/chat/chat_page.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/features/chats/chat_list_page.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/features/encryption/encryption_panel.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/state/chats_cubit.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/encryption/device_request_cubit.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/encryption/device_request_host.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/encryption/encryption_cubit.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/settings/chat_settings_cubit.dart';

import '../../support/fake_file_device.dart';
import 'support/fake_encryption.dart';

const _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

class _Repo implements ChatRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Bloc extends KostaDailyBloc {
  _Bloc() : super(repository: _Repo());

  final events = <KostaDailyEvent>[];
  String? problem;

  @override
  void add(KostaDailyEvent event) {
    events.add(event);
    switch (event) {
      case KostaDailySendText(:final result):
      case KostaDailyCreatePoll(:final result):
      case KostaDailyCreateChecklist(:final result):
      case KostaDailyAddTask(:final result):
      case KostaDailyAddMembers(:final result):
        result?.complete(problem);
      default:
        break;
    }
  }

  void set(KostaDailyState state) => emit(state);
}

class _TextDevice extends FakeFileDevice {
  String text = 'KEY:p';

  @override
  Future<String> readText(LocalFile file) async => text;
}

ChatRoom _room({
  String role = 'admin',
  String type = 'group',
  bool encrypted = false,
  DateTime? muted,
}) => ChatRoom(
  id: 1,
  title: 'Проект Альфа',
  roomType: type,
  myRole: role,
  unreadCount: 0,
  isCompanyChannel: false,
  isChannel: type == 'channel',
  canPost: true,
  encrypted: encrypted,
  mutedUntil: muted,
);

ChatMessage _text(int id, String body, {int author = 2, String? cipher}) =>
    ChatMessage(
      id: id,
      roomId: 1,
      authorUserId: author,
      messageKind: 'text',
      body: body,
      createdAt: DateTime(2026, 12, 15, 10, id),
      cipher: cipher,
    );

final _poll = ChatMessage(
  id: 20,
  roomId: 1,
  authorUserId: 1,
  messageKind: 'poll',
  body: 'Куда едем?',
  createdAt: DateTime(2026, 12, 15, 11),
  poll: const ChatPoll(
    id: 50,
    question: 'Куда едем?',
    options: [
      ChatPollOption(index: 0, text: 'Море', votes: 2),
      ChatPollOption(index: 1, text: 'Горы', votes: 1),
    ],
    myVotes: [0],
  ),
);

final _list = ChatMessage(
  id: 21,
  roomId: 1,
  authorUserId: 1,
  messageKind: 'checklist',
  body: 'Сборы',
  createdAt: DateTime(2026, 12, 15, 12),
  checklist: const ChatChecklist(
    id: 60,
    title: 'Сборы',
    tasks: [
      ChatTask(id: 1, text: 'Паспорт', completedBy: 2),
      ChatTask(id: 2, text: 'Билеты'),
    ],
    canToggle: true,
    canAppend: true,
    canRemove: true,
  ),
);

void main() {
  late _Bloc bloc;
  late SettingsCubit settings;
  late ChatsCubit chats;
  late FakeEncryption repository;
  late EncryptionCubit encryption;

  setUp(() {
    bloc = _Bloc();
    settings = SettingsCubit();
    chats = ChatsCubit(bloc: bloc, settings: settings, myName: 'Иван');
    repository = FakeEncryption();
  });

  tearDown(() async {
    await chats.close();
    await settings.close();
  });

  void show({
    ChatRoom? room,
    List<ChatMessage> messages = const [],
    ChatPins pins = const ChatPins(),
    List<ChatRoomMember> members = const [],
  }) => bloc.set(
    KostaDailyReady(
      meId: 1,
      rooms: [room ?? _room()],
      displayNames: const {2: 'Анна Петрова'},
      activeRoomId: 1,
      messages: messages,
      pins: pins,
      members: members,
      colleagues: const [
        ChatColleague(id: 2, name: 'Анна Петрова', email: 'a@kosta.test'),
        ChatColleague(id: 3, name: 'Борис Ким', email: 'b@kosta.test'),
      ],
    ),
  );

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view
      ..physicalSize = const Size(1080, 2340)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    encryption = EncryptionCubit(repository);
    addTearDown(encryption.close);
    final router = GoRouter(
      initialLocation: Routes.chat('1'),
      routes: [
        GoRoute(path: Routes.chats, builder: (_, _) => const ChatListPage()),
        GoRoute(path: Routes.chat('1'), builder: (_, _) => page),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<ChatRepository>.value(
        value: _Repo(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<SettingsCubit>.value(value: settings),
            BlocProvider<ChatsCubit>.value(value: chats),
            BlocProvider<KostaDailyBloc>.value(value: bloc),
            BlocProvider<EncryptionCubit>.value(value: encryption),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String text) async {
    await tester.longPress(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('Опрос: голос и завершение', (tester) async {
    show(messages: [_poll]);
    await pump(tester, const ChatPage(chatId: '1'));
    expect(find.text('3 голоса'), findsOneWidget);
    await tapText(tester, 'Горы');
    expect(bloc.events, contains(const KostaDailyVotePoll(50, 1)));
    await tapText(tester, 'Завершить опрос');
    expect(bloc.events, contains(const KostaDailyClosePoll(50)));
  }, variant: _platforms);

  testWidgets('Чек-лист: отметить, добавить, удалить', (tester) async {
    show(messages: [_list]);
    await pump(tester, const ChatPage(chatId: '1'));
    expect(find.text('1/2'), findsOneWidget);
    await tapText(tester, 'Билеты');
    expect(bloc.events, contains(const KostaDailyToggleTask(60, 2)));
    await tester.enterText(find.byType(TextField).first, 'Виза');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Добавить задачу'));
    await tester.pumpAndSettle();
    expect(bloc.events, contains(const KostaDailyAddTask(60, 'Виза')));
    await tester.tap(find.byTooltip('Удалить задачу').last);
    await tester.pumpAndSettle();
    expect(bloc.events, contains(const KostaDailyRemoveTask(60, 2)));
  }, variant: _platforms);

  testWidgets('Создание опроса из меню вложений', (tester) async {
    show();
    await pump(tester, const ChatPage(chatId: '1'));
    await tester.tap(find.byTooltip('Прикрепить'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Опрос или викторина');
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Обед?');
    await tester.enterText(fields.at(1), 'Плов');
    await tester.enterText(fields.at(2), 'Лагман');
    await tester.pumpAndSettle();
    await tapText(tester, 'Опубликовать');
    expect(
      bloc.events,
      contains(
        const KostaDailyCreatePoll(
          NewPoll(question: 'Обед?', options: ['Плов', 'Лагман']),
        ),
      ),
    );
  }, variant: _platforms);

  testWidgets('В канале нет чек-листов', (tester) async {
    show(room: _room(type: 'channel'));
    await pump(tester, const ChatPage(chatId: '1'));
    await tester.tap(find.byTooltip('Прикрепить'));
    await tester.pumpAndSettle();
    expect(find.text('Опрос или викторина'), findsOneWidget);
    expect(find.text('Чеклист'), findsNothing);
  });

  testWidgets('Стикер уходит как в вебе и запоминается', (tester) async {
    show();
    await pump(tester, const ChatPage(chatId: '1'));
    final sticker = chatStickerPacks.first.stickers.first;
    await tester.tap(find.byTooltip('Эмодзи, стикеры и GIF'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Стикеры');
    await tester.tap(find.text(sticker.glyph).last);
    await tester.pumpAndSettle();
    expect(bloc.events, contains(KostaDailySendText(stickerBody(sticker.id))));
    expect(settings.state.recentStickers, [sticker.id]);
  });

  testWidgets('Неотправленный текст остаётся в поле', (tester) async {
    show();
    bloc.problem = 'нет сети';
    await pump(tester, const ChatPage(chatId: '1'));
    await tester.enterText(find.byType(TextField).last, 'Важное');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Отправить'));
    await tester.pumpAndSettle();
    expect(find.text('Важное'), findsOneWidget);
  });

  testWidgets('Поиск по сообщениям', (tester) async {
    show(
      messages: [
        for (var i = 1; i <= 40; i++)
          _text(i, i % 20 == 0 ? 'договор $i' : 'обычное $i'),
      ],
    );
    await pump(tester, const ChatPage(chatId: '1'));
    await tester.tap(find.byTooltip('Действия'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Поиск по чату');
    await tester.enterText(
      find.widgetWithText(TextField, 'Поиск по сообщениям'),
      'ДОГОВОР',
    );
    await tester.pumpAndSettle();
    expect(find.text('1 из 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Предыдущее совпадение'));
    await tester.pumpAndSettle();
    expect(find.text('2 из 2'), findsOneWidget);
    expect(
      find.textContaining('договор 20', findRichText: true),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'ДОГОВОР'),
      'нет такого',
    );
    await tester.pumpAndSettle();
    expect(find.text('Нет'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть поиск'));
    await tester.pumpAndSettle();
    expect(find.text('Нет'), findsNothing);
  }, variant: _platforms);

  testWidgets('Закреплённое сообщение открывается в ленте', (tester) async {
    show(
      messages: [for (var i = 1; i <= 60; i++) _text(i, 'сообщение $i')],
      pins: const ChatPins(
        canPin: true,
        items: [
          ChatPinnedMessage(
            messageId: 2,
            preview: 'важный закреп',
            messageKind: 'text',
            authorUserId: 2,
          ),
          ChatPinnedMessage(
            messageId: 58,
            preview: 'второй закреп',
            messageKind: 'text',
            authorUserId: 2,
          ),
        ],
      ),
    );
    await pump(tester, const ChatPage(chatId: '1'));
    expect(find.text('сообщение 2'), findsNothing);
    await tester.tap(find.textContaining('важный закреп'));
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('сообщение 2'), findsOneWidget);
    expect(find.textContaining('второй закреп'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('Удаление просит подтвердить', (tester) async {
    show(messages: [_text(3, 'Моё', author: 1)]);
    await pump(tester, const ChatPage(chatId: '1'));
    await menu(tester, 'Моё');
    await tapText(tester, 'Удалить');
    expect(find.text('Удалить сообщение?'), findsOneWidget);
    expect(bloc.events.whereType<KostaDailyDeleteMessage>(), isEmpty);
    await tapText(tester, 'Удалить');
    expect(bloc.events, contains(const KostaDailyDeleteMessage(3)));
  }, variant: _platforms);

  testWidgets('Чужое удаляет только администратор группы', (tester) async {
    show(
      room: _room(role: 'member'),
      messages: [_text(3, 'Чужое')],
    );
    await pump(tester, const ChatPage(chatId: '1'));
    await menu(tester, 'Чужое');
    expect(find.text('Ответить'), findsOneWidget);
    expect(find.text('Удалить'), findsNothing);
    expect(find.text('Изменить'), findsNothing);
  });

  testWidgets('Отключение уведомлений на срок', (tester) async {
    show();
    await pump(tester, const ChatPage(chatId: '1'));
    await tester.tap(find.byTooltip('Действия'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Уведомления');
    await tapText(tester, 'На 8 часов');
    expect(
      bloc.events,
      contains(const KostaDailyMuteRoom(roomId: 1, minutes: 480)),
    );
  }, variant: _platforms);

  testWidgets('Участники: роли, добавление, исключение', (tester) async {
    show(
      members: const [
        ChatRoomMember(userId: 1, role: 'admin'),
        ChatRoomMember(userId: 2, role: 'member'),
      ],
    );
    await pump(tester, const ChatInfoPanel(chatId: '1'));
    expect(find.text('админ'), findsOneWidget);
    await tapText(tester, 'Добавить участников');
    expect(find.text('Анна Петрова'), findsNothing);
    await tapText(tester, 'Борис Ким');
    await tapText(tester, 'Добавить (1)');
    expect(bloc.events, contains(const KostaDailyAddMembers(1, [3])));
    await tester.tap(find.byTooltip('Исключить'));
    await tester.pumpAndSettle();
    expect(find.textContaining('больше не будет видеть'), findsOneWidget);
    await tapText(tester, 'Исключить');
    expect(bloc.events, contains(const KostaDailyRemoveMember(1, 2)));
  }, variant: _platforms);

  testWidgets('Обычный участник не управляет группой', (tester) async {
    show(
      room: _room(role: 'member'),
      members: const [ChatRoomMember(userId: 2, role: 'admin')],
    );
    await pump(tester, const ChatInfoPanel(chatId: '1'));
    expect(find.text('Добавить участников'), findsNothing);
    expect(find.text('Удалить группу'), findsNothing);
    expect(find.byTooltip('Исключить'), findsNothing);
  });

  group('Шифрование', () {
    late _TextDevice device;

    setUp(() => device = _TextDevice());

    Future<void> panel(
      WidgetTester tester,
      ChatEncryptionPhase phase, {
      bool canManage = false,
      bool hasCode = false,
      bool withChat = false,
      bool autoKeys = false,
      bool hasCompanyKey = true,
    }) async {
      repository.set(
        ChatEncryptionStatus(
          phase: phase,
          canManage: canManage,
          hasRecoveryCode: hasCode,
          autoKeys: autoKeys,
          hasCompanyKey: hasCompanyKey,
        ),
      );
      show();
      await tester.pump();
      await pump(
        tester,
        EncryptionPanel(
          chat: withChat ? chats.state.chatById('1') : null,
          device: device,
        ),
      );
    }

    testWidgets('Новое устройство видит число и может ввести код', (
      tester,
    ) async {
      await panel(tester, ChatEncryptionPhase.locked);
      expect(repository.calls, ['request']);
      expect(find.textContaining('Ответьте «Да, это я»'), findsOneWidget);
      repository.showNumber!('123 456');
      await tester.pumpAndSettle();
      expect(find.text('123 456'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField),
        '11111-22222-33333-44444-55555',
      );
      await tester.pumpAndSettle();
      repository.failure = const EncryptionProblem('Код не подходит');
      await tapText(tester, 'Открыть чаты');
      expect(find.text('Код не подходит'), findsOneWidget);
      repository.handover.completeError(
        const EncryptionProblem('На другом устройстве запрос отклонили'),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('запрос отклонили'), findsOneWidget);
      await tapText(tester, 'Начать заново');
      expect(repository.calls.where((c) => c == 'request'), hasLength(2));
    }, variant: _platforms);

    testWidgets('Администратор создаёт ключ компании', (tester) async {
      await panel(tester, ChatEncryptionPhase.off, canManage: true);
      await tapText(tester, 'Проверить файл и включить');
      expect(repository.calls, isEmpty);
      await tapText(tester, 'Сохранить файл ключа');
      expect(device.saved, ['kosta-daily-company-key.txt']);
      await tapText(tester, 'Проверить файл и включить');
      expect(repository.calls, ['company:KEY:p']);
    }, variant: _platforms);

    testWidgets('Сотрудник ждёт администратора', (tester) async {
      await panel(tester, ChatEncryptionPhase.off);
      expect(find.textContaining('ещё не включено'), findsOneWidget);
    });

    testWidgets('Чат: ожидание коллег, включение, код, выдача кода', (
      tester,
    ) async {
      await panel(
        tester,
        ChatEncryptionPhase.ready,
        canManage: true,
        withChat: true,
      );
      expect(find.textContaining('Ждём: Анна Петрова'), findsOneWidget);
      await tapText(tester, 'Включить сейчас');
      await tapText(tester, 'Включить');
      expect(repository.calls, ['on:1']);
      expect(
        find.textContaining('Пока не увидят переписку: Анна Петрова'),
        findsOneWidget,
      );
      await tapText(tester, 'Создать код');
      expect(find.text('11111-22222-33333-44444-55555'), findsOneWidget);
      await tapText(tester, 'Код сохранён');
      expect(repository.calls, isNot(contains('save')));
      await tester.enterText(find.widgetWithText(TextField, 'XXXXX'), '55555');
      await tester.pumpAndSettle();
      await tapText(tester, 'Код сохранён');
      expect(repository.calls, contains('save'));
      await tapText(tester, 'Выберите');
      await tapText(tester, 'Анна Петрова');
      await tapText(tester, 'Выбрать файл ключа');
      expect(repository.calls, contains('reissue:2:KEY:p'));
      expect(find.text('AAAAA-BBBBB-CCCCC-DDDDD-EEEEE'), findsOneWidget);
      await tapText(tester, 'Удалить ключ с устройства');
      expect(find.textContaining('только администратор'), findsOneWidget);
      await tapText(tester, 'Удалить');
      expect(repository.calls, contains('forget'));
    }, variant: _platforms);

    testWidgets('Плашка в списке чатов', (tester) async {
      repository.set(
        const ChatEncryptionStatus(phase: ChatEncryptionPhase.locked),
      );
      show(room: _room(encrypted: true));
      await tester.pump();
      await pump(tester, const ChatListPage());
      expect(find.bySemanticsLabel(RegExp('Зашифрован')), findsOneWidget);
      await tapText(tester, 'Подтвердить');
      expect(find.text('Подтвердить с другого устройства'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('Ключи на сервере: плашка ведёт к объяснению', (tester) async {
      repository.set(
        const ChatEncryptionStatus(
          phase: ChatEncryptionPhase.locked,
          autoKeys: true,
        ),
      );
      show(room: _room(encrypted: true));
      await tester.pump();
      await pump(tester, const ChatListPage());
      expect(find.textContaining('на прежнем устройстве'), findsOneWidget);
      await tapText(tester, 'Подробнее');
      expect(find.text('Шифрование'), findsOneWidget);
      expect(find.text('Проверить ещё раз'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('Ключи на сервере: ожидание ключа и код', (tester) async {
      await panel(tester, ChatEncryptionPhase.locked, autoKeys: true);
      expect(repository.calls, isEmpty);
      expect(find.byType(TextField), findsNothing);
      await tapText(tester, 'Проверить ещё раз');
      expect(repository.calls, ['check']);
      await tapText(tester, 'У меня есть код восстановления');
      await tester.enterText(
        find.byType(TextField),
        '11111-22222-33333-44444-55555',
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Открыть чаты');
      expect(repository.calls.last, 'unlock:11111-22222-33333-44444-55555');
    }, variant: _platforms);

    testWidgets('Ключи на сервере: коды и устройства не нужны', (tester) async {
      await panel(
        tester,
        ChatEncryptionPhase.ready,
        withChat: true,
        autoKeys: true,
      );
      expect(find.text('Ваши устройства'), findsOneWidget);
      expect(find.textContaining('Ждём: Анна Петрова'), findsOneWidget);
      expect(find.text('Проверить ключи'), findsNothing);
      expect(find.text('Код восстановления'), findsNothing);
      expect(find.text('Это устройство'), findsNothing);
      expect(find.text('Ещё не подключены'), findsNothing);
    }, variant: _platforms);

    testWidgets('Ключи на сервере: администратор подключает файлом', (
      tester,
    ) async {
      repository
        ..withoutServerKey = [1, 2]
        ..notKept = [2];
      await panel(
        tester,
        ChatEncryptionPhase.ready,
        canManage: true,
        autoKeys: true,
      );
      await tester.pumpAndSettle();
      expect(find.text('Новый код для сотрудника'), findsNothing);
      await tapText(tester, 'Подключить всех файлом ключа');
      expect(repository.calls, ['keep:1,2:KEY:p']);
      expect(find.text('Не получилось для: Анна Петрова'), findsOneWidget);
      repository.notKept = [];
      await tapText(tester, 'Подключить всех файлом ключа');
      expect(repository.calls.last, 'keep:2:KEY:p');
      expect(find.text('Ещё не подключены'), findsNothing);
    }, variant: _platforms);

    testWidgets('Ключи на сервере: без ключа компании подключать нечем', (
      tester,
    ) async {
      repository.withoutServerKey = [2];
      await panel(
        tester,
        ChatEncryptionPhase.ready,
        canManage: true,
        autoKeys: true,
        hasCompanyKey: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Ещё не подключены'), findsNothing);
    }, variant: _platforms);
  });

  group('Запрос нового устройства', () {
    late DeviceRequestCubit cubit;
    final navigator = GlobalKey<NavigatorState>();

    Future<void> host(WidgetTester tester) async {
      repository.request = const ChatDeviceRequest(id: 5, label: 'Chrome');
      repository.acceptance = Completer();
      cubit = DeviceRequestCubit(repository);
      addTearDown(cubit.close);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: const Scaffold(body: Text('Любая страница')),
          builder: (_, child) => DeviceRequestHost(
            cubit: cubit,
            navigator: navigator,
            child: child!,
          ),
        ),
      );
      repository.signals.add(null);
      await tester.pumpAndSettle();
      expect(find.text('Это вы входите в Kosta Daily?'), findsOneWidget);
      expect(find.textContaining('(Chrome)'), findsOneWidget);
    }

    testWidgets('Число проверяется и ключ передаётся', (tester) async {
      await host(tester);
      await tapText(tester, 'Да, это я');
      expect(find.text('Ждём новое устройство'), findsOneWidget);
      repository.acceptance.complete((typed) async => typed == '123456');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '000000');
      await tester.pumpAndSettle();
      await tapText(tester, 'Подтвердить');
      expect(find.textContaining('Число не совпало'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pumpAndSettle();
      await tapText(tester, 'Подтвердить');
      expect(find.text('Готово'), findsOneWidget);
      repository.request = null;
      await tapText(tester, 'Понятно');
      expect(find.text('Готово'), findsNothing);
      expect(find.text('Любая страница'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('Отказ предупреждает о чужом входе', (tester) async {
      await host(tester);
      await tapText(tester, 'Нет, отклонить');
      expect(repository.calls, ['decline:5']);
      expect(find.textContaining('под вашим именем'), findsOneWidget);
      await tapText(tester, 'Понятно');
      expect(find.text('Любая страница'), findsOneWidget);
    }, variant: _platforms);

    testWidgets('Отмена ожидания закрывает окно', (tester) async {
      await host(tester);
      await tapText(tester, 'Да, это я');
      await tapText(tester, 'Отмена');
      expect(repository.calls, ['accept:5', 'decline:5']);
      expect(find.text('Ждём новое устройство'), findsNothing);
    });
  });
}
