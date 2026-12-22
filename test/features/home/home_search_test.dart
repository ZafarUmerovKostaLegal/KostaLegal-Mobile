import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';
import 'package:kosta_legal/features/home/data/hub_tile_order_store.dart';
import 'package:kosta_legal/features/home/model/hub_create_action.dart';
import 'package:kosta_legal/features/home/model/hub_search.dart';
import 'package:kosta_legal/features/home/model/hub_sections.dart';
import 'package:kosta_legal/features/home/model/hub_tile.dart';
import 'package:kosta_legal/features/home/presentation/pages/home_page.dart';
import 'package:kosta_legal/features/home/presentation/widgets/home_search_bar.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_unread_controller.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _admin = User(
  id: 1,
  email: 'admin@example.test',
  displayName: 'Admin',
  role: 'Главный администратор',
  timeTrackingRole: 'manager',
);
const _employee = User(
  id: 2,
  email: 'employee@example.test',
  displayName: 'Employee',
  role: 'Сотрудник',
);
const _room = User(
  id: 3,
  email: 'smallmeetingroom@kostalegal.com',
  displayName: 'Room',
  role: 'Сотрудник',
);
const _scheduleOnly = User(
  id: 4,
  email: 'znurmatov@kostalegal.com',
  displayName: 'Schedule',
  role: 'Администратор',
  timeTrackingRole: 'manager',
);

void main() {
  group('filterHubTiles', () {
    final tiles = buildHubTiles(_admin);

    test('ignores case, outer spaces and the letter ё', () {
      expect(
        filterHubTiles(tiles, query: '  УЧЕТ ').map((tile) => tile.id),
        contains('timeTracking'),
      );
      expect(filterHubTiles(tiles, query: 'нет такого'), isEmpty);
    });

    test('finds modules by their web names', () {
      const names = {
        'todo': 'список дел',
        'tickets': 'заявки',
        'callSchedule': 'расписание звонков',
        'inventory': 'инвентаризация',
        'vacationSchedule': 'график отпусков',
        'admin': 'админ-панель',
      };
      for (final MapEntry(key: id, value: name) in names.entries) {
        expect(filterHubTiles(tiles, query: name).map((tile) => tile.id), [
          id,
        ], reason: name);
      }
    });

    test('an empty query keeps every tile', () {
      expect(filterHubTiles(tiles, query: '  '), tiles);
    });

    test('combines the section with the query', () {
      final finance = filterHubTiles(tiles, section: HubSectionId.finance);
      final ids = hubSections
          .firstWhere((item) => item.id == HubSectionId.finance)
          .tileIds;
      expect(finance, isNotEmpty);
      expect(finance.every((tile) => ids.contains(tile.id)), isTrue);
      expect(
        filterHubTiles(
          tiles,
          query: 'расходы',
          section: HubSectionId.finance,
        ).single.id,
        'expenses',
      );
      expect(
        filterHubTiles(tiles, query: 'расходы', section: HubSectionId.team),
        isEmpty,
      );
    });
  });

  group('availableCreateActions', () {
    test('follows module access', () {
      expect(availableCreateActions(null), isEmpty);
      expect(availableCreateActions(_admin), HubCreateAction.values);
      expect(
        availableCreateActions(_employee),
        isNot(contains(HubCreateAction.timeEntry)),
      );
      expect(availableCreateActions(_scheduleOnly), [
        HubCreateAction.timeEntry,
      ]);
      expect(availableCreateActions(_room), isEmpty);
    });

    test('IT staff cannot create tickets', () {
      const it = User(
        id: 5,
        email: 'it@example.test',
        displayName: 'IT',
        role: 'IT отдел',
      );
      expect(
        availableCreateActions(it),
        isNot(contains(HubCreateAction.ticket)),
      );
    });

    test('the location asks the page to open its create form', () {
      final uri = Uri.parse(HubCreateAction.ticket.location);
      expect(uri.path, AppRoutes.tickets);
      expect(AppRoutes.wantsCreate(uri), isTrue);
      expect(AppRoutes.wantsCreate(Uri.parse(AppRoutes.tickets)), isFalse);
    });
  });

  group('HomePage search', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await GetIt.I.reset();
      GetIt.I.registerSingleton(HubTileOrderStore(prefs));
    });

    tearDown(() => GetIt.I.reset());

    testWidgets('typing filters tiles and clearing restores them', (
      tester,
    ) async {
      await _pump(tester, _admin);
      expect(find.text('Kosta Legal AI'), findsOneWidget);
      expect(find.byTooltip('Очистить поиск'), findsNothing);
      expect(find.byType(LongPressDraggable<HubNavTile>), findsWidgets);

      await tester.enterText(find.byType(TextField), 'расх');
      await tester.pumpAndSettle();
      expect(find.text('Расходы'), findsOneWidget);
      expect(find.text('Kosta Legal AI'), findsNothing);
      expect(find.text('Команда и ресурсы'), findsNothing);
      expect(find.byType(LongPressDraggable<HubNavTile>), findsNothing);

      await tester.tap(find.byTooltip('Очистить поиск'));
      await tester.pumpAndSettle();
      expect(find.text('Kosta Legal AI'), findsOneWidget);
    });

    testWidgets('shows an empty state that resets the search', (tester) async {
      await _pump(tester, _admin);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Разделы не найдены'), findsOneWidget);

      await tester.tap(find.text('Показать все'));
      await tester.pumpAndSettle();
      expect(find.text('Kosta Legal AI'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('submit opens a single match and clears on return', (
      tester,
    ) async {
      final router = await _pump(tester, _admin);
      await tester.enterText(find.byType(TextField), 'расходы');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('page /expenses'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Kosta Legal AI'), findsOneWidget);
    });

    testWidgets('submit with several matches stays on the home page', (
      tester,
    ) async {
      await _pump(tester, _admin);
      await tester.enterText(find.byType(TextField), 'а');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('the filter limits sections and back resets it', (
      tester,
    ) async {
      await _pump(tester, _admin);
      await tester.tap(find.byTooltip('Фильтр разделов'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Документы и финансы').last);
      await tester.pumpAndSettle();
      expect(find.text('Расходы'), findsOneWidget);
      expect(find.text('Ежедневная работа'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Ежедневная работа'), findsOneWidget);
    });

    testWidgets('create opens the chosen form route', (tester) async {
      await _pump(tester, _employee);
      await tester.tap(find.byTooltip('Создать'));
      await tester.pumpAndSettle();
      expect(find.text('Запись времени'), findsNothing);
      await tester.tap(find.text('IT-заявка'));
      await tester.pumpAndSettle();
      expect(find.text('page /tickets?create=1'), findsOneWidget);
    });

    testWidgets('tapping the magnifier focuses a centered field', (
      tester,
    ) async {
      await _pump(tester, _admin);
      final icon = find.byIcon(Icons.search_rounded);
      expect(
        tester.getCenter(find.byType(EditableText)).dy,
        closeTo(tester.getCenter(icon).dy, 1),
      );
      await tester.tap(icon);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('meeting rooms have no search bar', (tester) async {
      await _pump(tester, _room);
      expect(find.byType(HomeSearchBar), findsNothing);
      expect(find.text('Kosta Legal AI'), findsNothing);
    });

    testWidgets('the last tile scrolls clear of the bar', (tester) async {
      await _pump(tester, _admin);
      await tester.drag(find.byType(ListView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      final lastTile = find
          .byType(LongPressDraggable<HubNavTile>)
          .evaluate()
          .map((element) => element.renderObject! as RenderBox)
          .map((box) => box.localToGlobal(Offset(0, box.size.height)).dy)
          .reduce((a, b) => a > b ? a : b);
      expect(lastTile, lessThan(tester.getTopLeft(find.byType(TextField)).dy));
    });

    testWidgets('the bar fits a narrow screen with large text', (tester) async {
      await _pump(tester, _admin, size: const Size(320, 640), textScale: 2);
      await tester.enterText(find.byType(TextField), 'учет');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

Future<GoRouter> _pump(
  WidgetTester tester,
  User user, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1
    ..padding = const FakeViewPadding(bottom: 24);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final auth = _Auth(user);
  addTearDown(auth.close);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: HomePage()),
      ),
      for (final path in [AppRoutes.expenses, AppRoutes.tickets])
        GoRoute(
          path: path,
          builder: (_, state) => Scaffold(body: Text('page ${state.uri}')),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: auth),
        ChangeNotifierProvider<ChatUnreadController>(
          create: (_) => _NoUnread(),
        ),
      ],
      child: MaterialApp.router(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

class _Auth extends Cubit<AuthState> implements AuthBloc {
  _Auth(User user) : super(AuthAuthenticated(user));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoUnread extends ChangeNotifier implements ChatUnreadController {
  @override
  int get total => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
