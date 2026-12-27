import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/notifications/domain/app_notification.dart';
import 'package:kosta_legal/features/notifications/presentation/bloc/notifications_cubit.dart';

import 'notifications_test_support.dart';

void main() {
  late FakeNotificationsRepository repository;
  late FakeNotificationsLive live;
  late NotificationsCubit cubit;

  setUp(() {
    repository = FakeNotificationsRepository();
    live = FakeNotificationsLive();
    cubit = NotificationsCubit(repository: repository, live: live);
  });
  tearDown(() => cubit.close());

  test('start loads the list and counts what is not read yet', () async {
    repository.saved[7] = {'a', 'gone'};
    await cubit.start(employee);
    expect(live.connects, 1);
    expect(cubit.state.items.map((row) => row.uuid), ['b', 'a']);
    expect(cubit.state.unread, 1);
    expect(cubit.state.readIds, {'a'});
    expect(cubit.state.canPublish, isFalse);
  });

  test('an employee marks as read only on the device', () async {
    await cubit.start(employee);
    await cubit.readAll();
    expect(cubit.state.unread, 0);
    expect(repository.saved[7], {'a', 'b'});
    expect(repository.archived, isEmpty);
  });

  test('a writer archives only own personal items', () async {
    repository.archiveFailure = const ServerException('нет');
    await cubit.start(partner);
    await cubit.readAll();
    await cubit.readAll();
    expect(repository.archived, ['b']);
    expect(cubit.state.unread, 0);
    expect(cubit.state.items, hasLength(2));
  });

  test('live items appear for their recipient only', () async {
    await cubit.start(employee);
    live.receivedController
      ..add(const AppNotification(uuid: 'mine', title: 'M', recipientId: 7))
      ..add(const AppNotification(uuid: 'other', title: 'O', recipientId: 8));
    await pumpEventQueue();
    expect(cubit.state.items.map((row) => row.uuid), ['b', 'a', 'mine']);
    expect(cubit.state.unread, 3);
  });

  test('a restored connection reloads the list', () async {
    await cubit.start(employee);
    repository.items = [announcement];
    live.connectedController.add(null);
    await pumpEventQueue();
    expect(cubit.state.items, [announcement]);
  });

  test('a failed load keeps the previous list', () async {
    await cubit.start(employee);
    repository.failure = const ServerException('Сбой');
    await cubit.load();
    expect(cubit.state.error, 'Сбой');
    expect(cubit.state.loading, isFalse);
    expect(cubit.state.items, hasLength(2));
  });

  test('an answer that comes after sign-out is ignored', () async {
    repository.gate = Completer();
    final started = cubit.start(employee);
    await cubit.stop();
    repository.gate!.complete();
    await started;
    expect(cubit.state, const NotificationsState());
    expect(live.disconnects, 1);
  });

  test('a published item is shown as already read', () async {
    await cubit.start(partner);
    expect(await cubit.publish('Новость', 'Текст'), isNull);
    expect(repository.published, [('Новость', 'Текст')]);
    expect(cubit.state.items.first.uuid, 'new');
    expect(cubit.state.isRead(cubit.state.items.first), isTrue);
    expect(repository.archived, isEmpty);

    repository.failure = const ServerException('Нельзя');
    expect(await cubit.publish('Новость', 'Текст'), 'Нельзя');
  });
}
