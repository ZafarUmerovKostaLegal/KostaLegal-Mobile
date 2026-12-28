import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/home/data/hub_tile_order_store.dart';
import '../../features/home/domain/hub_tile_order_repository.dart';
import '../locale/app_locale_controller.dart';
import '../network/api_client.dart';
import '../theme/theme_controller.dart';
import 'modules/auth_module.dart';
import 'modules/chat_module.dart';
import 'modules/greetings_module.dart';
import 'modules/notifications_module.dart';
import 'modules/operations_module.dart';
import 'modules/time_tracking_module.dart';

final sl = GetIt.instance;

Future<void> initDependencies({GetIt? container}) async {
  final registry = container ?? sl;
  final prefs = await SharedPreferences.getInstance();

  final localeController = AppLocaleController(prefs);
  await localeController.load();

  final themeController = ThemeController(prefs);
  await themeController.load();

  registry.registerSingleton(prefs);
  registry.registerSingleton<HubTileOrderRepository>(HubTileOrderStore(prefs));
  registry.registerSingleton(
    localeController,
    dispose: (controller) => controller.dispose(),
  );
  registry.registerSingleton(
    themeController,
    dispose: (controller) => controller.dispose(),
  );
  registry.registerLazySingleton(
    () => ApiClient(sessionTokens: registry()),
    dispose: (client) => client.close(),
  );

  registerAuth(registry);
  registerAttendance(registry);
  await registerChat(registry);
  registerExpenses(registry);
  registerTickets(registry);
  registerVacation(registry);
  registerTodo(registry);
  registerInventory(registry);
  registerContacts(registry);
  registerAdmin(registry);
  registerAccounting(registry);
  registerNotifications(registry);
  registerCallSchedule(registry);
  registerCorrespondence(registry);
  registerLegalHub(registry);
  registerFileManager(registry);
  registerHr(registry);
  registerItSecurity(registry);
  registerTimeTracking(registry);
  registerGreetings(registry);
}
