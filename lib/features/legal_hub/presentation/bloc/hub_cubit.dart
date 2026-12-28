import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/hub_layout.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';

const hubBoardNotReady =
    'Настройки доски не загрузились. Обновите страницу и попробуйте ещё раз.';

class HubState extends Equatable {
  const HubState({
    this.tasks = const [],
    this.columns = hubColumns,
    this.teams = const [],
    this.stats = const HubStats(),
    this.layout = const HubLayout(),
    this.loading = true,
    this.error,
    this.teamError,
  });

  final List<HubTask> tasks;
  final List<HubColumn> columns;
  final List<HubTeam> teams;
  final HubStats stats;
  final HubLayout layout;
  final bool loading;
  final String? error;
  final String? teamError;

  HubState copyWith({
    List<HubTask>? tasks,
    List<HubColumn>? columns,
    List<HubTeam>? teams,
    HubStats? stats,
    HubLayout? layout,
    bool? loading,
    String? Function()? error,
    String? Function()? teamError,
  }) => HubState(
    tasks: tasks ?? this.tasks,
    columns: columns ?? this.columns,
    teams: teams ?? this.teams,
    stats: stats ?? this.stats,
    layout: layout ?? this.layout,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    teamError: teamError == null ? this.teamError : teamError(),
  );

  @override
  List<Object?> get props => [
    tasks,
    columns,
    teams,
    stats,
    layout,
    loading,
    error,
    teamError,
  ];
}

class HubCubit extends Cubit<HubState> {
  HubCubit({
    required HubRepository repository,
    required this.user,
    this.changes = const Stream.empty(),
    this.delay = const Duration(milliseconds: 600),
  }) : _repository = repository,
       super(const HubState()) {
    _changes = changes.listen((_) => refreshSoon());
  }

  final HubRepository _repository;
  final User? user;
  final Stream<void> changes;
  final Duration delay;
  late final StreamSubscription<void> _changes;
  Timer? _timer;
  int _request = 0;
  bool _boardReady = false;

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _changes.cancel();
    return super.close();
  }

  void refreshSoon() {
    _timer?.cancel();
    if (!isClosed) _timer = Timer(delay, load);
  }

  Future<void> load() async {
    if (isClosed) return;
    final request = ++_request;
    bool stale() => isClosed || request != _request;
    emit(state.copyWith(loading: true, error: () => null));
    unawaited(_loadTeam(stale));
    try {
      final tasks = await _repository.tasks();
      if (!stale()) emit(state.copyWith(tasks: tasks, loading: false));
    } catch (e) {
      if (stale()) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> _loadTeam(bool Function() stale) async {
    String? problem;
    Future<void> part<T>(
      Future<T> request,
      HubState Function(T value) apply,
    ) async {
      try {
        final value = await request;
        if (!stale()) emit(apply(value));
      } catch (e) {
        problem ??= userErrorText(e);
      }
    }

    await Future.wait([
      part(_repository.board(), (board) {
        _boardReady = true;
        return state.copyWith(columns: board.columns, layout: board.layout);
      }),
      part(_repository.teams(), (teams) => state.copyWith(teams: teams)),
      part(_repository.stats(), (stats) => state.copyWith(stats: stats)),
    ]);
    if (!stale()) emit(state.copyWith(teamError: () => problem));
  }

  void put(HubTask task) {
    if (isClosed) return;
    final known = state.tasks.any((row) => row.id == task.id);
    _request++;
    emit(
      state.copyWith(
        loading: false,
        tasks: known
            ? [for (final row in state.tasks) row.id == task.id ? task : row]
            : [task, ...state.tasks],
      ),
    );
    refreshSoon();
  }

  Future<({HubTask? task, String? error})> create(HubDraft draft) async {
    try {
      final task = await _repository.create(draft);
      put(task);
      return (task: task, error: null);
    } catch (e) {
      return (task: null, error: userErrorText(e));
    }
  }

  Future<String?> saveLayout(HubLayout layout) async {
    if (!_boardReady) return hubBoardNotReady;
    final before = state.layout;
    emit(state.copyWith(layout: layout));
    try {
      final saved = await _repository.saveLayout(layout);
      if (!isClosed) emit(state.copyWith(layout: saved));
      return null;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(layout: before));
      return userErrorText(e);
    }
  }

  Future<String?> saveColumns(List<HubColumn> columns) async {
    if (!_boardReady) return hubBoardNotReady;
    final before = state.columns;
    emit(state.copyWith(columns: columns));
    try {
      final saved = await _repository.saveColumns(columns);
      if (!isClosed) emit(state.copyWith(columns: saved));
      return null;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(columns: before));
      return userErrorText(e);
    }
  }

  Future<String?> grant(HubTeam team, HubPerson person, DateTime until) =>
      _access(() => _repository.grantAccess(team.id, person, until));

  Future<String?> revoke(HubTeam team, HubGrant grant) =>
      _access(() => _repository.revokeAccess(team.id, grant.id));

  Future<String?> _access(Future<void> Function() run) async {
    try {
      await run();
    } catch (e) {
      return userErrorText(e);
    }
    unawaited(load());
    return null;
  }
}
