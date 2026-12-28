import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/app_notification.dart';
import '../../domain/notifications_logic.dart';
import '../../domain/notifications_repository.dart';

class NotificationsState extends Equatable {
  const NotificationsState({
    this.user,
    this.items = const [],
    this.readIds = const {},
    this.loading = false,
    this.error,
  });

  final User? user;
  final List<AppNotification> items;
  final Set<String> readIds;
  final bool loading;
  final String? error;

  bool get canPublish => canPublishNotifications(user?.role, user?.position);

  bool isRead(AppNotification item) => readIds.contains(item.uuid);

  int get unread => items.where((item) => !isRead(item)).length;

  NotificationsState copyWith({
    User? user,
    List<AppNotification>? items,
    Set<String>? readIds,
    bool? loading,
    String? Function()? error,
  }) => NotificationsState(
    user: user ?? this.user,
    items: items ?? this.items,
    readIds: readIds ?? this.readIds,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [user, items, readIds, loading, error];
}

class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit({
    required NotificationsRepository repository,
    required NotificationsLive live,
  }) : _repository = repository,
       _live = live,
       super(const NotificationsState()) {
    _received = _live.received.listen(_onReceived);
    _connected = _live.connected.listen((_) => load());
  }

  final NotificationsRepository _repository;
  final NotificationsLive _live;
  late final StreamSubscription<AppNotification> _received;
  late final StreamSubscription<void> _connected;

  bool _active(int userId) => !isClosed && state.user?.id == userId;

  Future<void> start(User user) async {
    if (state.user?.id == user.id) {
      emit(state.copyWith(user: user));
    } else {
      emit(
        NotificationsState(user: user, readIds: _repository.readIds(user.id)),
      );
    }
    await Future.wait([_live.connect(), load()]);
  }

  Future<void> stop() async {
    if (!isClosed) emit(const NotificationsState());
    await _live.disconnect();
  }

  Future<void> load() async {
    final userId = state.user?.id;
    if (userId == null || isClosed) return;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final items = sortedNotifications(await _repository.list());
      if (!_active(userId)) return;
      final known = {for (final item in items) item.uuid};
      emit(
        state.copyWith(
          items: items,
          readIds: state.readIds.intersection(known),
          loading: false,
        ),
      );
    } catch (e) {
      if (!_active(userId)) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  void _onReceived(AppNotification item) {
    final userId = state.user?.id;
    if (userId == null || isClosed) return;
    if (item.personal && item.recipientId != userId) return;
    emit(
      state.copyWith(
        items: sortedNotifications([
          for (final row in state.items)
            if (row.uuid != item.uuid) row,
          item,
        ]),
      ),
    );
  }

  Future<void> open(AppNotification item) => _markRead([item]);

  Future<Uint8List> photo(String path) => _repository.photo(path);

  Future<void> readAll() => _markRead(state.items);

  Future<void> _markRead(List<AppNotification> items) async {
    final userId = state.user?.id;
    final fresh = [
      for (final item in items)
        if (!state.isRead(item)) item,
    ];
    if (userId == null || fresh.isEmpty) return;
    final read = {...state.readIds, for (final item in fresh) item.uuid};
    final canArchive = state.canPublish;
    emit(state.copyWith(readIds: read));
    await _repository.saveReadIds(userId, read);
    if (!canArchive) return;
    for (final item in fresh) {
      if (item.recipientId != userId) continue;
      try {
        await _repository.archive(item.uuid);
      } catch (_) {}
    }
  }

  Future<String?> publish(String title, String description) async {
    final userId = state.user?.id;
    try {
      final item = await _repository.publish(
        title: title,
        description: description,
      );
      if (userId != null && _active(userId)) {
        emit(
          state.copyWith(items: sortedNotifications([...state.items, item])),
        );
        await _markRead([item]);
      }
      return null;
    } catch (e) {
      return userErrorText(e);
    }
  }

  @override
  Future<void> close() async {
    await _received.cancel();
    await _connected.cancel();
    return super.close();
  }
}
