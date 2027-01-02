import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/error_guard.dart';
import 'app/kosta_legal_app.dart';
import 'core/config/env_loader.dart';
import 'core/di/injection.dart';
import 'core/locale/app_locale_controller.dart';
import 'core/platform/app_platform.dart';
import 'core/router/app_router.dart';
import 'core/theme/system_ui.dart';
import 'core/theme/theme_controller.dart';
import 'core/widgets/liquid_glass.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/festive/presentation/festive_controller.dart';
import 'features/kosta_daily/presentation/chat_notification_service.dart';
import 'features/kosta_daily/presentation/chat_unread_controller.dart';
import 'features/kosta_daily/presentation/encryption/device_request_cubit.dart';
import 'features/kosta_daily/presentation/settings/chat_settings_cubit.dart';
import 'features/notifications/presentation/bloc/notifications_cubit.dart';
import 'features/postcard/presentation/postcard_cubit.dart';
import 'features/time_tracking/presentation/bloc/calendar_reminder_cubit.dart';
import 'features/time_tracking/presentation/outlook_time_request.dart';
import 'features/time_tracking/presentation/tt_global_timer_controller.dart';
import 'features/time_tracking/presentation/tt_timer_live_activity_service.dart';
import 'features/time_tracking/presentation/tt_timer_overlay_prefs.dart';
import 'features/time_tracking/presentation/tt_timer_pip_service.dart';
import 'features/time_tracking/presentation/tt_timer_reminder_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandlers();
  await _launch();
}

Future<void> _launch() async {
  try {
    runApp(await _prepare());
  } catch (error, stack) {
    reportAppError(error, stack, 'launching the application');
    await guardStartupStep('resetting dependencies', sl.reset);
    runApp(StartupFailureApp(key: UniqueKey(), onRetry: _launch));
  }
}

Future<Widget> _prepare() async {
  await guardStartupStep('loading the environment', loadEnv);
  await Future.wait([
    initializeDateFormatting('ru'),
    initializeDateFormatting('en'),
  ]);
  await initDependencies();
  if (AppPlatform.isCupertino) await LiquidGlassShader.load();

  final themeController = sl<ThemeController>();
  await guardStartupStep(
    'configuring the system bars',
    () => AppSystemUi.configure(mode: themeController.mode),
  );

  final authBloc = sl<AuthBloc>();
  final routerRefresh = GoRouterAuthRefresh(authBloc);
  final router = createAppRouter(
    authBloc: authBloc,
    refreshListenable: routerRefresh,
    container: sl,
  );
  final notifications = sl<ChatNotificationService>();
  final globalTimer = sl<TtGlobalTimerController>();
  final pipService = sl<TtTimerPipService>();
  await guardStartupStep('starting the timer overlay', pipService.start);
  await guardStartupStep(
    'starting the timer live activity',
    () async => sl<TtTimerLiveActivityService>().start(),
  );
  await guardStartupStep(
    'starting the timer reminder',
    () async => sl<TtTimerReminderService>().start(),
  );
  return KostaLegalApp(
    authBloc: authBloc,
    router: router,
    localeController: sl<AppLocaleController>(),
    themeController: themeController,
    globalTimer: globalTimer,
    overlayPrefs: sl<TtTimerOverlayPrefs>(),
    pipService: pipService,
    chatSettings: sl<ChatSettingsCubit>(),
    chatUnread: sl<ChatUnreadController>(),
    inbox: sl<NotificationsCubit>(),
    deviceRequests: sl<DeviceRequestCubit>(),
    reminders: sl<CalendarReminderCubit>(),
    timeRequest: sl<OutlookTimeRequest>(),
    festive: sl<FestiveController>(),
    postcards: sl<PostcardCubit>(),
    startNotifications: notifications.start,
    stopNotifications: ({signedOut = false}) =>
        notifications.stop(signedOut: signedOut),
    setNotificationRouteHandler: (handler) =>
        notifications.onOpenRoom = handler,
    disposeRouterRefresh: routerRefresh.dispose,
  );
}
