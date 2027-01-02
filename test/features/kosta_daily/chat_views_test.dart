import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_repository.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_bloc.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_event.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_state.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/core/router/app_router.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/core/theme/app_theme.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/models/models.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/features/chat/chat_page.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/features/chats/chat_list_page.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/state/chats_cubit.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/encryption/encryption_cubit.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/settings/chat_settings_cubit.dart';

import 'support/fake_encryption.dart';

class _Repo implements ChatRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Bloc extends KostaDailyBloc {
  _Bloc() : super(repository: _Repo());

  final events = <KostaDailyEvent>[];

  @override
  void add(KostaDailyEvent event) => events.add(event);

  void set(KostaDailyState state) => emit(state);
}

const _me = 1;

const _planning = ChatRoom(
  id: 1,
  title: 'Планирование',
  roomType: 'group',
  myRole: 'member',
  unreadCount: 0,
  isCompanyChannel: false,
  isChannel: false,
  canPost: true,
);

const _news = ChatRoom(
  id: 2,
  title: 'Новости',
  roomType: 'group',
  myRole: 'member',
  unreadCount: 3,
  isCompanyChannel: false,
  isChannel: false,
  canPost: true,
);

const _question = ChatMessage(
  id: 8,
  roomId: 1,
  authorUserId: 2,
  messageKind: 'text',
  body: 'Проверка',
  createdAt: null,
  reactions: [
    ChatReaction(emoji: '👍', count: 2, userIds: [1, 2]),
  ],
);

const _answer = ChatMessage(
  id: 9,
  roomId: 1,
  authorUserId: _me,
  messageKind: 'text',
  body: 'Готово',
  createdAt: null,
  replyTo: ChatReplyTo(
    messageId: 3,
    authorUserId: 2,
    body: 'Старое сообщение',
    isDeleted: false,
  ),
);

KostaDailyReady _ready({int? active}) => KostaDailyReady(
  meId: _me,
  rooms: const [_planning, _news],
  displayNames: const {2: 'Анна Петрова'},
  activeRoomId: active,
  messages: active == 1 ? const [_question, _answer] : const [],
);

void main() {
  late _Bloc bloc;
  late SettingsCubit settings;
  late ChatsCubit chats;
  late EncryptionCubit encryption;

  setUp(() {
    bloc = _Bloc();
    settings = SettingsCubit();
    chats = ChatsCubit(bloc: bloc, settings: settings, myName: 'Иван');
    encryption = EncryptionCubit(FakeEncryption());
  });

  tearDown(() async {
    await encryption.close();
    await chats.close();
    await settings.close();
  });

  test('адаптер превращает данные сервера в модели Kosta Chat', () async {
    bloc.set(_ready(active: 1));
    await Future<void>.delayed(Duration.zero);

    final state = chats.state;
    expect(state.me.name, 'Иван');
    expect(state.user('2')?.name, 'Анна Петрова');
    final chat = state.chatById('1')!;
    expect(chat.title, 'Планирование');
    expect(chat.type, ChatType.group);
    expect(chat.messages.map((m) => m.text), ['Проверка', 'Готово']);
    expect(chat.messages.last.isMine, isTrue);
    expect(chat.messages.first.reactions, {'👍': 2});
    expect(chat.messages.first.myReactions, {'👍'});
    expect(chat.messages.last.quote?.text, 'Старое сообщение');
    expect(state.chatById('2')!.unread, 3);
  });

  test('действия экранов уходят в bloc', () async {
    bloc.set(_ready(active: 1));
    await Future<void>.delayed(Duration.zero);

    chats.enterChat('2', Object());
    chats.sendText('1', ' Ответ ', replyToId: '8');
    chats.toggleReaction('1', '8', '🔥');
    expect(chats.openDirect('2'), isNull);

    expect(bloc.events, [
      const KostaDailyRoomOpened(2),
      const KostaDailyReplyStarted(_question),
      const KostaDailySendText('Ответ'),
      const KostaDailyToggleReaction(messageId: 8, emoji: '🔥'),
      const KostaDailyCreateDm(2),
    ]);
  });

  Widget app(String location, Widget Function(GoRouterState) page) {
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: Routes.chats,
          builder: (context, state) => const ChatListPage(),
        ),
        GoRoute(
          path: '${Routes.chats}/chats/:chatId',
          builder: (context, state) => page(state),
        ),
      ],
    );
    return MultiBlocProvider(
      providers: [
        BlocProvider<SettingsCubit>.value(value: settings),
        BlocProvider<ChatsCubit>.value(value: chats),
        BlocProvider<KostaDailyBloc>.value(value: bloc),
        BlocProvider<EncryptionCubit>.value(value: encryption),
      ],
      child: RepositoryProvider<ChatRepository>.value(
        value: _Repo(),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
  }

  testWidgets('список чатов: поиск и открытие чата', (tester) async {
    bloc.set(_ready());
    await tester.pumpWidget(
      app(
        Routes.chats,
        (state) => Text('открыт ${state.pathParameters['chatId']}'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'новост');
    await tester.pumpAndSettle();
    expect(find.text('Планирование'), findsNothing);
    await tester.tap(find.text('Новости'));
    await tester.pumpAndSettle();
    expect(find.text('открыт 2'), findsOneWidget);
  });

  testWidgets(
    'кнопка рядом с поиском создаёт группу',
    (tester) async {
      bloc.set(_ready());
      await tester.pumpWidget(app(Routes.chats, (_) => const SizedBox()));
      await tester.pumpAndSettle();
      final button = find.byTooltip('Новый чат');
      expect(
        tester.getTopLeft(button).dx,
        greaterThan(tester.getTopRight(find.byType(TextField)).dx),
      );
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text('Личное сообщение'), findsOneWidget);
      await tester.tap(find.text('Создать группу'));
      await tester.pumpAndSettle();
      expect(find.text('Название группы'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets('поиск чатов стоит внизу и не закрывает последний чат', (
    tester,
  ) async {
    bloc.set(_ready());
    await tester.pumpWidget(app(Routes.chats, (_) => const SizedBox()));
    await tester.pumpAndSettle();
    final screen = tester.getSize(find.byType(ChatListPage)).height;
    final search = tester.getRect(find.byType(TextField));
    expect(search.top, greaterThan(screen - 100));
    final list = tester.widget<ListView>(find.byType(ListView).first);
    expect(
      list.padding!.resolve(TextDirection.ltr).bottom,
      greaterThan(screen - search.top),
    );
  });

  testWidgets('вкладка «Сотрудники»: весь справочник и личный чат', (
    tester,
  ) async {
    bloc.set(
      _ready().copyWith(
        colleagues: const [
          ChatColleague(id: _me, name: 'Иван', email: 'me@kosta.test'),
          ChatColleague(
            id: 5,
            name: 'Борис Ким',
            email: 'bkim@kosta.test',
            position: 'Partner',
          ),
          ChatColleague(
            id: 2,
            name: 'Анна Петрова',
            email: 'apetrova@kosta.test',
            position: 'Associate',
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      app(
        Routes.chats,
        (state) => Text('открыт ${state.pathParameters['chatId']}'),
      ),
    );
    await tester.pumpAndSettle();

    expect(chats.state.contacts.map((u) => u.name), [
      'Анна Петрова',
      'Борис Ким',
    ]);
    await tester.tap(find.text('Сотрудники'));
    await tester.pumpAndSettle();
    expect(find.text('bkim@kosta.test'), findsOneWidget);
    expect(find.text('Partner'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'bkim');
    await tester.pumpAndSettle();
    expect(find.text('Анна Петрова'), findsNothing);
    await tester.tap(find.text('Борис Ким'));
    await tester.pump();
    expect(bloc.events, contains(const KostaDailyCreateDm(5)));
  });

  testWidgets(
    'экран чата отправляет сообщение',
    (tester) async {
      bloc.set(_ready(active: 1));
      await tester.pumpWidget(
        app(
          Routes.chat('1'),
          (state) => ChatPage(chatId: state.pathParameters['chatId']!),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Проверка'), findsOneWidget);
      await tester.enterText(find.byType(TextField), ' Ответ ');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Отправить'));
      await tester.pump();

      expect(bloc.events, contains(const KostaDailySendText('Ответ')));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
