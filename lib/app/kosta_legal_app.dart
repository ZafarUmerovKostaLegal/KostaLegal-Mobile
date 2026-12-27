import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart'
    show ChangeNotifierProvider, MultiProvider, Provider;

import '../core/locale/app_locale_controller.dart';
import '../core/router/app_routes.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/system_ui.dart';
import '../core/theme/theme_controller.dart';
import '../core/widgets/app_scroll_behavior.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/bloc/auth_state.dart';
import '../features/kosta_daily/presentation/chat_unread_controller.dart';
import '../features/kosta_daily/presentation/settings/chat_settings_cubit.dart';
import '../features/notifications/presentation/bloc/notifications_cubit.dart';
import '../features/time_tracking/presentation/tt_global_timer_controller.dart';
import '../features/time_tracking/presentation/tt_timer_overlay_prefs.dart';
import '../features/time_tracking/presentation/tt_timer_pip_service.dart';
import '../features/time_tracking/presentation/widgets/tt_global_timer_bar.dart';
import '../features/time_tracking/presentation/widgets/tt_timer_pip_face.dart';

class KostaLegalApp extends StatefulWidget {
  const KostaLegalApp({
    super.key,
    required this.authBloc,
    required this.router,
    required this.localeController,
    required this.themeController,
    required this.globalTimer,
    required this.overlayPrefs,
    required this.pipService,
    required this.chatSettings,
    required this.chatUnread,
    required this.inbox,
    required this.startNotifications,
    required this.stopNotifications,
    required this.setNotificationRouteHandler,
    required this.disposeRouterRefresh,
  });

  final AuthBloc authBloc;
  final GoRouter router;
  final AppLocaleController localeController;
  final ThemeController themeController;
  final TtGlobalTimerController globalTimer;
  final TtTimerOverlayPrefs overlayPrefs;
  final TtTimerPipService pipService;
  final ChatSettingsCubit chatSettings;
  final ChatUnreadController chatUnread;
  final NotificationsCubit inbox;
  final Future<void> Function(int userId) startNotifications;

  final Future<void> Function({bool signedOut}) stopNotifications;
  final void Function(void Function(int roomId)? handler)
  setNotificationRouteHandler;
  final VoidCallback disposeRouterRefresh;

  @override
  State<KostaLegalApp> createState() => _KostaLegalAppState();
}

class _KostaLegalAppState extends State<KostaLegalApp> {
  late final StreamSubscription<AuthState> _authSubscription;
  late final Listenable _settings;

  @override
  void initState() {
    super.initState();
    _settings = Listenable.merge([
      widget.localeController,
      widget.themeController,
      widget.pipService,
    ]);
    widget.setNotificationRouteHandler(
      (roomId) => widget.router.go(AppRoutes.kostaDailyRoomPath(roomId)),
    );
    _authSubscription = widget.authBloc.stream.listen(_onAuthState);
    _onAuthState(widget.authBloc.state);
  }

  void _onAuthState(AuthState state) {
    if (state is AuthAuthenticated) {
      unawaited(widget.startNotifications(state.user.id));
      unawaited(widget.chatUnread.start());
      unawaited(widget.inbox.start(state.user));
      unawaited(widget.globalTimer.bindUser(state.user.id));
    } else if (state is AuthUnauthenticated || state is AuthFailureState) {
      unawaited(widget.stopNotifications(signedOut: true));
      unawaited(widget.inbox.stop());
      unawaited(widget.globalTimer.bindUser(null));
    }
  }

  @override
  void dispose() {
    unawaited(_authSubscription.cancel());
    widget.setNotificationRouteHandler(null);
    unawaited(widget.stopNotifications());
    widget.router.dispose();
    widget.disposeRouterRefresh();
    unawaited(widget.authBloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.localeController),
        ChangeNotifierProvider.value(value: widget.themeController),
        ChangeNotifierProvider.value(value: widget.globalTimer),
        ChangeNotifierProvider.value(value: widget.pipService),
        ChangeNotifierProvider.value(value: widget.chatUnread),
        Provider.value(value: widget.overlayPrefs),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: widget.authBloc),
          BlocProvider.value(value: widget.chatSettings),
          BlocProvider.value(value: widget.inbox),
        ],
        child: ListenableBuilder(
          listenable: _settings,
          builder: (context, _) {
            final mode = widget.themeController.mode;
            final locked = widget.pipService.isActive;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppSystemUi.overlayForThemeMode(
                locked ? ThemeMode.dark : mode,
              ),
              child: MaterialApp.router(
                title: 'Kosta Legal',
                debugShowCheckedModeBanner: false,
                scrollBehavior: const AppScrollBehavior(),
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: locked ? ThemeMode.dark : mode,
                locale: widget.localeController.locale,
                supportedLocales: AppLocaleController.supported,
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                routerConfig: widget.router,
                builder: (context, child) {
                  return Stack(
                    alignment: Alignment.topLeft,
                    fit: StackFit.expand,
                    children: [
                      TickerMode(
                        enabled: !locked,
                        child: IgnorePointer(
                          ignoring: locked,
                          child: Stack(
                            alignment: Alignment.topLeft,
                            fit: StackFit.expand,
                            children: [
                              ?child,
                              if (!locked) const TtGlobalTimerOverlay(),
                            ],
                          ),
                        ),
                      ),
                      if (locked)
                        const Positioned.fill(
                          child: AbsorbPointer(child: TtTimerPipFace()),
                        ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
