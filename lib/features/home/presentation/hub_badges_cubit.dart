import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../auth/domain/entities/user.dart';
import '../domain/hub_badges.dart';

class HubBadgesCubit extends Cubit<Map<HubBadgeKind, HubBadge>> {
  HubBadgesCubit(
    this._repository, {
    Stream<void> changes = const Stream.empty(),
    Duration interval = const Duration(seconds: 45),
  }) : _interval = interval,
       super(const {}) {
    _changes = changes.listen((_) => refresh());
  }

  final HubBadgesRepository _repository;
  final Duration _interval;
  late final StreamSubscription<void> _changes;
  Timer? _timer;
  User? _user;
  Future<void>? _running;
  bool _again = false;

  void bind(User? user) {
    if (user == _user && (user == null || _timer != null)) return;
    if (user?.id != _user?.id) emit(const {});
    _user = user;
    if (user == null) return pause();
    resume();
  }

  void resume() {
    if (_user == null || isClosed) return;
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) => refresh());
    unawaited(refresh());
  }

  void pause() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh() {
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    return _running = _load().whenComplete(() {
      _running = null;
      if (!_again) return;
      _again = false;
      unawaited(refresh());
    });
  }

  Future<void> _load() async {
    final user = _user;
    if (user == null || isClosed) return;
    final kinds = _repository.kindsFor(user);
    final loaded = <HubBadgeKind, HubBadge>{};
    await Future.wait([
      for (final kind in kinds)
        _repository
            .load(kind, user)
            .then<void>((badge) => loaded[kind] = badge, onError: (_) {}),
    ]);
    if (isClosed || _user != user) return;
    emit({
      for (final kind in kinds)
        if (loaded[kind] ?? state[kind] case final badge? when !badge.isEmpty)
          kind: badge,
    });
  }

  @override
  Future<void> close() async {
    pause();
    await _changes.cancel();
    return super.close();
  }
}
