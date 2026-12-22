import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/home/data/hub_tile_order_store.dart';
import 'package:kosta_legal/features/home/model/hub_sections.dart';
import 'package:kosta_legal/features/home/model/hub_tile.dart';
import 'package:kosta_legal/features/home/presentation/widgets/home_nav_tiles.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_unread_controller.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const employee = User(
  id: 1,
  email: 'employee@example.test',
  displayName: 'Employee',
  role: 'Сотрудник',
);
const administrator = User(
  id: 2,
  email: 'admin@example.test',
  displayName: 'Admin',
  role: 'Главный администратор',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final getIt = GetIt.instance;
    await getIt.reset();
    getIt.registerSingleton(HubTileOrderStore(prefs));
  });

  tearDown(() async {
    await GetIt.instance.reset();
  });

  test('role-hidden tiles stay out of hub sections', () {
    final employeeTiles = buildHubTiles(employee);
    final adminTiles = buildHubTiles(administrator);
    expect(employeeTiles.map((tile) => tile.id), isNot(contains('home')));
    expect(
      employeeTiles.map((tile) => tile.id),
      isNot(contains('timeTracking')),
    );

    final employeeSections = buildHubSections(employeeTiles);
    expect(
      employeeSections.expand((entry) => entry.tiles.map((tile) => tile.id)),
      isNot(contains('accounting')),
    );

    final adminFinance = buildHubSections(
      adminTiles,
    ).where((entry) => entry.section.id == HubSectionId.finance);
    expect(
      adminFinance.expand((entry) => entry.tiles.map((tile) => tile.path)),
      contains(AppRoutes.accounting),
    );
  });

  test('hub keeps configured tile order and ignores unknown ids', () {
    final tiles = buildHubTiles(administrator);
    final ordinary = buildHubSections(tiles);
    final reordered = buildHubSections([
      const HubNavTile(
        id: 'unknown',
        path: '/unknown',
        label: 'Unknown',
        icon: Icons.error,
      ),
      ...tiles.reversed,
    ]);
    expect(reordered.map((entry) => entry.section.id), HubSectionId.values);
    expect(
      reordered.expand((entry) => entry.tiles.map((tile) => tile.id)),
      ordinary.expand((entry) => entry.tiles.map((tile) => tile.id)),
    );
    expect(reordered.first.tiles.first, kostaLegalAiTile);
  });

  test('custom section order is applied before defaults', () {
    final tiles = buildHubTiles(administrator);
    final custom = buildHubSections(
      tiles,
      customOrders: {
        'finance': ['admin', 'expenses'],
      },
    );
    final finance = custom
        .firstWhere((entry) => entry.section.id == HubSectionId.finance)
        .tiles
        .map((tile) => tile.id)
        .toList();
    expect(finance.first, 'admin');
    expect(finance[1], 'expenses');
    expect(finance, containsAll(['accounting', 'correspondence']));
  });

  test('every visible module has a tile in exactly one hub section', () {
    const user = User(
      id: 3,
      email: 'zumerov@kostalegal.com',
      displayName: 'Full access',
      role: 'Главный администратор',
      timeTrackingRole: 'manager',
    );
    final tiles = buildHubTiles(user).map((tile) => tile.id).toList();
    final placed = [for (final section in hubSections) ...section.tileIds];
    expect(placed.toSet(), hasLength(placed.length));
    expect(placed, unorderedEquals(tiles));
  });

  test('restricted accounts do not get the AI tile', () {
    const room = User(
      id: 4,
      email: 'smallmeetingroom@kostalegal.com',
      displayName: 'Room',
      role: 'Сотрудник',
    );
    expect(buildHubTiles(room).map((tile) => tile.id), ['callSchedule']);
  });

  testWidgets('tapping a card opens its route', (tester) async {
    final tiles = buildHubTiles(employee);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: ListView(children: [HomeNavTiles(tiles: tiles)]),
          ),
        ),
        GoRoute(
          path: AppRoutes.expenses,
          builder: (_, _) => const Scaffold(body: Text('Expense destination')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<ChatUnreadController>(
        create: (_) => _NoUnread(),
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    expect(find.text('Kosta Legal AI'), findsOneWidget);
    expect(find.text('Расходы'), findsOneWidget);

    await tester.ensureVisible(find.text('Расходы'));
    await tester.tap(find.text('Расходы'));
    await tester.pumpAndSettle();
    expect(find.text('Expense destination'), findsOneWidget);
  });
}

class _NoUnread extends ChangeNotifier implements ChatUnreadController {
  @override
  int get total => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
