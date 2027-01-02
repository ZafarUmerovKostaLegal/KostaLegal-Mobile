import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:kosta_legal/app/kosta_legal_app.dart';
import 'package:kosta_legal/core/di/injection.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/core/locale/app_locale_controller.dart';
import 'package:kosta_legal/core/router/app_router.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/shell/widgets/app_header_bar.dart';
import 'package:kosta_legal/core/theme/theme_controller.dart';
import 'package:kosta_legal/core/widgets/app_sheet.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';
import 'package:kosta_legal/features/file_manager/presentation/pages/file_manager_page.dart';
import 'package:kosta_legal/features/hr/presentation/pages/hr_page.dart';
import 'package:kosta_legal/features/it_security/presentation/pages/it_security_page.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/domain/repositories/auth_repository.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_event.dart';
import 'package:kosta_legal/features/auth/presentation/pages/login_page.dart';
import 'package:kosta_legal/features/auth/presentation/pages/splash_page.dart';
import 'package:kosta_legal/features/auth/presentation/widgets/microsoft_login_button.dart';
import 'package:kosta_legal/features/home/presentation/pages/home_page.dart';
import 'package:kosta_legal/features/home/presentation/widgets/home_hub_greeting.dart';
import 'package:kosta_legal/features/festive/presentation/festive_controller.dart';
import 'package:kosta_legal/features/postcard/presentation/postcard_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/calendar_reminder_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/outlook_time_request.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/kosta_daily_scope.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_unread_controller.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/encryption/device_request_cubit.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/settings/chat_settings_cubit.dart';
import 'package:kosta_legal/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:kosta_legal/features/info/presentation/pages/faq_page.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/time_tracking_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_partner_confirmation.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_admin_repositories.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/report_preview_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/time_tracking_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/project_detail_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/tt_project_form_page.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_statistics_panel.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_global_timer_controller.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_overlay_prefs.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_pip_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('splash, login, and home share one auth session', (tester) async {
    SharedPreferences.setMockInitialValues({'snowfall_disabled': true});
    final container = GetIt.asNewInstance();
    await initDependencies(container: container);
    addTearDown(container.reset);
    await container.unregister<AuthRepository>();
    container.registerSingleton<AuthRepository>(_AuthRepository());
    await container.unregister<TimeTrackingRepository>();
    container.registerSingleton<TimeTrackingRepository>(_Timesheet());
    await container.unregister<TtReportsRepository>();
    final reports = _Reports();
    container.registerSingleton<TtReportsRepository>(reports);

    final auth = container<AuthBloc>();
    final refresh = GoRouterAuthRefresh(auth);
    final router = createAppRouter(
      authBloc: auth,
      refreshListenable: refresh,
      container: container,
    );
    final startedFor = <int>[];
    var stops = 0;
    void Function(int)? openRoom;
    await tester.pumpWidget(
      KostaLegalApp(
        authBloc: auth,
        router: router,
        localeController: container(),
        themeController: container(),
        globalTimer: container<TtGlobalTimerController>(),
        overlayPrefs: container<TtTimerOverlayPrefs>(),
        pipService: container<TtTimerPipService>(),
        chatSettings: container<ChatSettingsCubit>(),
        chatUnread: container<ChatUnreadController>(),
        inbox: container<NotificationsCubit>(),
        deviceRequests: container<DeviceRequestCubit>(),
        reminders: container<CalendarReminderCubit>(),
        timeRequest: container<OutlookTimeRequest>(),
        festive: container<FestiveController>(),
        postcards: container<PostcardCubit>(),
        startNotifications: (id) async => startedFor.add(id),
        stopNotifications: ({signedOut = false}) async {
          stops++;
        },
        setNotificationRouteHandler: (handler) => openRoom = handler,
        disposeRouterRefresh: refresh.dispose,
      ),
    );
    expect(find.byType(SplashPage), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(startedFor, isEmpty);
    expect(stops, 1);

    await tester.tap(find.byType(MicrosoftLoginButton));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(startedFor, [7]);
    expect(openRoom, isNotNull);
    expect(tester.takeException(), isNull);

    final homeContext = tester.element(find.byType(HomePage));
    expect(
      homeContext.read<AppLocaleController>(),
      same(container<AppLocaleController>()),
    );
    expect(
      homeContext.read<ThemeController>(),
      same(container<ThemeController>()),
    );

    router.go(AppRoutes.timeTracking);
    await tester.pumpAndSettle();
    expect(find.byType(TimeTrackingPage), findsOneWidget);
    final badgeCalls = reports.listCalls;
    expect(badgeCalls, greaterThanOrEqualTo(1));
    await tester.tap(find.text('Отчёты'));
    await tester.pumpAndSettle();
    expect(reports.listCalls, greaterThan(badgeCalls));
    await tester.tap(find.text('Превью'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportPreviewPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(openRoom, isNull);
    expect(stops, 2);
    expect(auth.isClosed, isTrue);
  });

  testWidgets('an expired session returns to login with a reason', (
    tester,
  ) async {
    final router = await _signIn(
      tester,
      const User(
        id: 22,
        email: 'employee@example.test',
        displayName: 'Employee',
        role: 'Сотрудник',
      ),
    );
    final auth = tester.element(find.byType(HomePage)).read<AuthBloc>();
    router.push(AppRoutes.faq);
    await tester.pumpAndSettle();
    auth.add(const AuthSessionExpired());
    await _pumpFor(tester, const Duration(seconds: 2));
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(FaqPage), findsNothing);
    expect(find.text('Сессия истекла. Войдите снова.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a schedule-only account sees two tiles and one tab', (
    tester,
  ) async {
    final router = await _signIn(
      tester,
      const User(
        id: 8,
        email: 'znurmatov@kostalegal.com',
        displayName: 'Schedule Only',
        role: 'Администратор',
        timeTrackingRole: 'manager',
      ),
    );
    expect(find.text('Учёт времени'), findsOneWidget);
    expect(find.text('Файловый менеджер'), findsOneWidget);
    expect(find.text('Расходы'), findsNothing);

    router.go(AppRoutes.expenses);
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);

    router.go(AppRoutes.timeTracking);
    await tester.pumpAndSettle();
    expect(find.byType(TimeTrackingPage), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
    expect(find.byType(NavigationRail), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('home quick create opens the time entry editor once', (
    tester,
  ) async {
    await _signIn(
      tester,
      const User(
        id: 10,
        email: 'manager@example.test',
        displayName: 'Manager',
        role: 'Администратор',
        timeTrackingRole: 'manager',
      ),
    );
    await tester.tap(find.byTooltip('Создать'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Запись времени'));
    await tester.pumpAndSettle();
    expect(find.byType(TimeTrackingPage), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);

    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отчёты'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Время').last);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (role, invoices) in [
    ('Администратор', true),
    ('Сотрудник', false),
  ]) {
    testWidgets('time tracking tabs for $role', (tester) async {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = await _signIn(
        tester,
        User(
          id: 16,
          email: 'manager@example.test',
          displayName: 'Manager',
          role: role,
          timeTrackingRole: 'manager',
        ),
      );
      router.go(AppRoutes.timeTracking);
      await tester.pumpAndSettle();
      final bar = tester.widget<FloatingNavBar>(find.byType(FloatingNavBar));
      expect(bar.items.map((item) => item.label), [
        'Время',
        'Расходы',
        'Отчёты',
        if (invoices) 'Счета',
        'Ещё',
      ]);
      await tester.tap(find.text('Ещё'));
      await tester.pumpAndSettle();
      expect(find.text('Клиенты'), findsOneWidget);
      expect(find.text('Статистика'), findsOneWidget);
      expect(find.text('Счета'), invoices ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('a section opened on iOS closes with an edge swipe', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = await _signIn(
      tester,
      const User(
        id: 21,
        email: 'employee@example.test',
        displayName: 'Employee',
        role: 'Сотрудник',
      ),
    );
    router.push(AppRoutes.faq);
    await tester.pumpAndSettle();
    expect(find.byType(FaqPage), findsOneWidget);

    await tester.flingFrom(const Offset(2, 400), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.byType(FaqPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('time tracking floats its navigation on phones', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = await _signIn(
      tester,
      const User(
        id: 12,
        email: 'manager@example.test',
        displayName: 'Manager',
        role: 'Администратор',
        timeTrackingRole: 'manager',
      ),
    );
    router.go(AppRoutes.timeTracking);
    await tester.pumpAndSettle();
    final bar = find.byType(FloatingNavBar);
    expect(bar, findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    final barTop = tester.getTopLeft(bar).dy;
    expect(
      tester.getBottomLeft(find.byType(FloatingActionButton)).dy,
      lessThanOrEqualTo(barTop),
    );
    await tester.tap(find.descendant(of: bar, matching: find.text('Расходы')));
    await tester.pumpAndSettle();
    expect(tester.widget<FloatingNavBar>(bar).selectedIndex, 1);
    expect(
      tester.getBottomLeft(find.byType(FloatingActionButton)).dy,
      lessThanOrEqualTo(barTop),
    );

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    tester.view.resetViewInsets();

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('system back on home clears the search before exit', (
    tester,
  ) async {
    await _signIn(
      tester,
      const User(
        id: 11,
        email: 'employee@example.test',
        displayName: 'Employee',
        role: 'Сотрудник',
      ),
    );
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Legal Hub'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Legal Hub'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sections animate in and back with the header title', (
    tester,
  ) async {
    final router = await _signIn(
      tester,
      const User(
        id: 13,
        email: 'employee@example.test',
        displayName: 'Employee',
        role: 'Сотрудник',
      ),
    );
    router.push(AppRoutes.faq);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(FaqPage), findsOneWidget);
    expect(tester.getTopLeft(find.byType(FaqPage)).dx, greaterThan(0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(FaqPage)).dx, 0);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(FaqPage), findsOneWidget);
    expect(find.byType(HomePage), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(FaqPage), findsNothing);

    router.push(AppRoutes.faq);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(FaqPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the shared header glides away for Kosta Daily and returns', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 90);
    addTearDown(tester.view.reset);
    final router = await _signIn(
      tester,
      const User(
        id: 14,
        email: 'employee@example.test',
        displayName: 'Employee',
        role: 'Сотрудник',
      ),
    );
    final header = find.byType(AppHeaderBar);
    final greeting = find.byType(HomeHubGreeting);
    final greetingTop = tester.getTopLeft(greeting).dy;
    double chatInset() =>
        MediaQuery.paddingOf(tester.element(find.byType(KostaDailyScope))).top;
    expect(tester.getTopLeft(header).dy, 0);
    expect(greetingTop, greaterThan(tester.getBottomLeft(header).dy));

    router.push(AppRoutes.kostaDaily);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.getTopLeft(header).dy, lessThan(0));
    expect(tester.getTopLeft(greeting).dy, greetingTop);
    expect(chatInset(), 30);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(header, findsNothing);
    expect(chatInset(), 30);

    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await _pumpFor(tester, const Duration(milliseconds: 300));
    for (final surface in [
      find.byType(KostaDailyScope),
      find.descendant(
        of: find.byType(KostaDailyScope),
        matching: find.byType(Scaffold),
      ),
    ]) {
      expect(tester.getBottomLeft(surface.first).dy, screen.height);
    }
    tester.view.resetViewInsets();
    await _pumpFor(tester, const Duration(milliseconds: 300));

    router.go(AppRoutes.home);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getTopLeft(header).dy, lessThan(0));
    expect(chatInset(), 30);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(tester.getTopLeft(header).dy, 0);
    expect(find.byType(KostaDailyScope), findsNothing);
    expect(tester.getTopLeft(greeting).dy, greetingTop);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sheets stay below the shared header', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 500)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _signIn(
      tester,
      const User(
        id: 15,
        email: 'employee@example.test',
        displayName: 'Employee',
        role: 'Сотрудник',
      ),
    );
    showAppSheet<void>(
      context: tester.element(find.byType(HomePage)),
      expand: true,
      builder: (_) => const Text('sheet body'),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('sheet body')).dy,
      greaterThan(tester.getBottomLeft(find.byType(AppHeaderBar)).dy),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('direct links respect module access', (tester) async {
    final router = await _signIn(
      tester,
      const User(
        id: 9,
        email: 'employee@example.test',
        displayName: 'Employee',
        role: 'Сотрудник',
      ),
    );
    for (final path in [
      AppRoutes.accounting,
      AppRoutes.accountingInvoices,
      AppRoutes.hr,
      AppRoutes.admin,
      AppRoutes.attendance,
      AppRoutes.contacts,
      AppRoutes.itSecurity,
      AppRoutes.timeTracking,
    ]) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget, reason: path);
    }
    router.go(AppRoutes.fileManager);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(HomePage), findsNothing);
    expect(find.byType(FileManagerPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a partner opens HR', (tester) async {
    final router = await _signIn(
      tester,
      const User(
        id: 12,
        email: 'partner@example.test',
        displayName: 'Partner',
        role: 'Партнер',
      ),
    );
    router.go(AppRoutes.hr);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(HrPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a main administrator opens project pages', (tester) async {
    final router = await _signIn(
      tester,
      const User(
        id: 14,
        email: 'main@example.test',
        displayName: 'Main',
        role: 'Главный администратор',
        timeTrackingRole: 'manager',
      ),
    );
    router.go(AppRoutes.newProjectPath(clientId: 'c1'));
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(ProjectFormPage), findsOneWidget);
    expect(find.text('Новый проект'), findsOneWidget);
    router.go(AppRoutes.projectDetailPath('p1', clientId: 'c1'));
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(ProjectDetailPage), findsOneWidget);
    expect(find.text('Проект'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a manager opens statistics from the more menu', (tester) async {
    final router = await _signIn(
      tester,
      const User(
        id: 15,
        email: 'manager@example.test',
        displayName: 'Manager',
        role: 'Администратор',
        timeTrackingRole: 'manager',
      ),
    );
    router.go(AppRoutes.timeTracking);
    await _pumpFor(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Ещё'));
    await _pumpFor(tester, const Duration(seconds: 1));
    await tester.tap(find.text('Статистика'));
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(TtStatisticsPanel), findsOneWidget);
    expect(find.text('Выбирать пока не из чего'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a listed login opens IT security', (tester) async {
    final router = await _signIn(
      tester,
      const User(
        id: 13,
        email: 'zumerov@kostalegal.com',
        displayName: 'Security',
        role: 'Администратор',
      ),
    );
    router.go(AppRoutes.itSecurity);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(ItSecurityPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _pumpFor(WidgetTester tester, Duration total) async {
  const step = Duration(milliseconds: 50);
  for (var t = Duration.zero; t < total; t += step) {
    await tester.pump(step);
  }
}

Future<GoRouter> _signIn(WidgetTester tester, User user) async {
  SharedPreferences.setMockInitialValues({'snowfall_disabled': true});
  final container = GetIt.asNewInstance();
  await initDependencies(container: container);
  addTearDown(container.reset);
  await container.unregister<AuthRepository>();
  container.registerSingleton<AuthRepository>(_AuthRepository(user));
  await container.unregister<TimeTrackingRepository>();
  container.registerSingleton<TimeTrackingRepository>(_Timesheet());
  await container.unregister<TtReportsRepository>();
  container.registerSingleton<TtReportsRepository>(_Reports());

  final auth = container<AuthBloc>();
  final refresh = GoRouterAuthRefresh(auth);
  final router = createAppRouter(
    authBloc: auth,
    refreshListenable: refresh,
    container: container,
  );
  await tester.pumpWidget(
    KostaLegalApp(
      authBloc: auth,
      router: router,
      localeController: container(),
      themeController: container(),
      globalTimer: container<TtGlobalTimerController>(),
      overlayPrefs: container<TtTimerOverlayPrefs>(),
      pipService: container<TtTimerPipService>(),
      chatSettings: container<ChatSettingsCubit>(),
      chatUnread: container<ChatUnreadController>(),
      inbox: container<NotificationsCubit>(),
      deviceRequests: container<DeviceRequestCubit>(),
      reminders: container<CalendarReminderCubit>(),
      timeRequest: container<OutlookTimeRequest>(),
      festive: container<FestiveController>(),
      postcards: container<PostcardCubit>(),
      startNotifications: (_) async {},
      stopNotifications: ({signedOut = false}) async {},
      setNotificationRouteHandler: (_) {},
      disposeRouterRefresh: refresh.dispose,
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 1400));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(MicrosoftLoginButton));
  await tester.pumpAndSettle();
  expect(find.byType(HomePage), findsOneWidget);
  return router;
}

class _AuthRepository implements AuthRepository {
  _AuthRepository([
    this.user = const User(
      id: 7,
      email: 'user@example.test',
      displayName: 'Test User',
      timeTrackingRole: 'manager',
    ),
  ]);

  final User user;

  @override
  Future<Either<Failure, User>> checkAuthStatus() async =>
      const Left(NotAuthenticatedFailure());

  @override
  Future<Either<Failure, User>> loginWithMicrosoft() async => Right(user);

  @override
  Future<Either<Failure, void>> logout() async => const Right(null);
}

class _Timesheet extends Fake implements TimeTrackingRepository {
  @override
  Future<Either<Failure, List<TimeEntry>>> listEntries({
    required int authUserId,
    required String from,
    required String to,
  }) async => const Right([]);

  @override
  Future<Either<Failure, List<TimesheetProjectOption>>> loadTimesheetProjects({
    required int authUserId,
    bool includeClosed = true,
  }) async => const Right([]);

  @override
  Future<Either<Failure, List<WeeklySubmission>>> listWeeklySubmissions({
    required int authUserId,
    String? from,
    String? to,
  }) async => const Right([]);

  @override
  Future<RunningTimer?> readRunningTimer(int authUserId) async => null;
}

class _Reports extends Fake implements TtReportsRepository {
  int listCalls = 0;

  @override
  Future<List<TtPendingReport>> listPending() async {
    listCalls++;
    return [];
  }

  @override
  Future<TtPendingPage> listPendingConfirmations({
    bool allScope = false,
    TtReviewPriority? priority,
    int page = 1,
    int pageSize = 50,
  }) async {
    listCalls++;
    return const TtPendingPage(items: []);
  }

  @override
  Future<TtReportPage> fetchReport(TtReportQuery query) async =>
      const TtReportPage(rows: [], page: 1, totalPages: 1, totalEntries: 0);

  @override
  Future<List<TtReportFilterUser>> listFilterUsers() async => const [];
}
