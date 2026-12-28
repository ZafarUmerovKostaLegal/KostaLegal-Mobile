import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/notifications/domain/app_notification.dart';
import 'package:kosta_legal/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:kosta_legal/features/notifications/presentation/widgets/notifications_bell.dart';

import 'notifications_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  Future<(FakeNotificationsRepository, NotificationsCubit)> open(
    WidgetTester tester,
    User user, {
    FakeNotificationsRepository? source,
  }) async {
    final repository = source ?? FakeNotificationsRepository();
    final cubit = NotificationsCubit(
      repository: repository,
      live: FakeNotificationsLive(),
    );
    addTearDown(cubit.close);
    await cubit.start(user);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const Scaffold(body: Center(child: NotificationsBell())),
        ),
        GoRoute(
          path: '/ticket/:uuid',
          builder: (_, state) =>
              Scaffold(body: Text('ticket ${state.pathParameters['uuid']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byType(NotificationsBell));
    await tester.pumpAndSettle();
    return (repository, cubit);
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    testWidgets('opening an item reads it and leads to the ticket', (
      tester,
    ) async {
      final (_, cubit) = await open(tester, employee);
      expect(find.byTooltip('Новое уведомление'), findsNothing);
      await tester.tap(find.text('Заявка согласована'));
      await tester.pumpAndSettle();
      expect(cubit.state.unread, 1);
      expect(find.text('Принтер'), findsOneWidget);

      await tester.tap(find.text('К списку'));
      await tester.pumpAndSettle();
      expect(find.text('Собрание'), findsOneWidget);

      await tester.tap(find.text('Заявка согласована'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Перейти'));
      await tester.pumpAndSettle();
      expect(
        find.text('ticket 11111111-2222-3333-4444-555555555555'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a photo is shown and can be loaded again', (tester) async {
      final repository = FakeNotificationsRepository()
        ..photoFailure = Exception('сеть')
        ..items = [
          personalTicket,
          const AppNotification(
            uuid: 'p',
            title: 'С фото',
            photoPath: 'n/a.png',
          ),
        ];
      await open(tester, employee, source: repository);
      await tester.tap(find.text('С фото'));
      await tester.pumpAndSettle();
      expect(find.text('Не удалось загрузить фото'), findsOneWidget);
      repository.photoFailure = null;
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate((w) => w is Image && w.semanticLabel != null),
        findsOneWidget,
      );
      expect(repository.photos, ['n/a.png', 'n/a.png']);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('search narrows the list and read all clears the badge', (
      tester,
    ) async {
      await open(tester, employee);
      await tester.enterText(find.byType(EditableText), 'собрание');
      await tester.pumpAndSettle();
      expect(find.text('Заявка согласована'), findsNothing);
      await tester.enterText(find.byType(EditableText), 'пусто');
      await tester.pumpAndSettle();
      expect(find.text('Ничего не нашли'), findsOneWidget);
      await tester.tap(find.byTooltip('Прочитать все'));
      await tester.pumpAndSettle();
      expect(find.text('Непрочитанных: 2'), findsNothing);
      expect(find.byTooltip('Прочитать все'), findsNothing);
    }, variant: variant);

    testWidgets('a partner publishes a notification', (tester) async {
      final (repository, _) = await open(tester, partner);
      await tester.tap(find.byTooltip('Новое уведомление'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Отправить всем'));
      await tester.pumpAndSettle();
      expect(find.text('Укажите заголовок'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('notification-title')),
        'Новость',
      );
      await tester.enterText(
        find.byKey(const ValueKey('notification-text')),
        'Текст',
      );
      await tester.tap(find.text('Отправить всем'));
      await tester.pumpAndSettle();
      expect(repository.published, [('Новость', 'Текст')]);
      expect(find.text('Новость'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);
  }
}
