import 'dart:async';
import 'dart:math';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../../domain/admin_repository.dart';

const adminUsersPageSize = 24;
const _maxReload = 200;
const _searchDelay = Duration(milliseconds: 300);

class AdminUsersState extends Equatable {
  const AdminUsersState({
    this.filter = const AdminUsersFilter(),
    this.users = const [],
    this.total = 0,
    this.summary = const AdminUsersSummary(),
    this.serverPositions = const [],
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.busy = const {},
  });

  final AdminUsersFilter filter;
  final List<AdminUser> users;
  final int total;
  final AdminUsersSummary summary;
  final List<String> serverPositions;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final Set<int> busy;

  bool get hasMore => users.length < total;

  List<String> get positions => positionCatalog(serverPositions, users);

  AdminUser? userById(int id) =>
      users.where((user) => user.id == id).firstOrNull;

  AdminUsersState copyWith({
    AdminUsersFilter? filter,
    List<AdminUser>? users,
    int? total,
    AdminUsersSummary? summary,
    List<String>? serverPositions,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
    Set<int>? busy,
  }) => AdminUsersState(
    filter: filter ?? this.filter,
    users: users ?? this.users,
    total: total ?? this.total,
    summary: summary ?? this.summary,
    serverPositions: serverPositions ?? this.serverPositions,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [
    filter,
    users,
    total,
    summary,
    serverPositions,
    loading,
    loadingMore,
    error,
    busy,
  ];
}

class AdminUsersCubit extends Cubit<AdminUsersState> {
  AdminUsersCubit({
    required AdminRepository repository,
    required this.access,
    this.onOwnRoleChanged,
  }) : _repository = repository,
       super(const AdminUsersState());

  final AdminRepository _repository;
  final AdminAccess access;
  final void Function()? onOwnRoleChanged;
  Timer? _searchTimer;
  int _request = 0;

  void _emit(AdminUsersState next) {
    if (!isClosed) emit(next);
  }

  @override
  Future<void> close() {
    _searchTimer?.cancel();
    return super.close();
  }

  Future<void> start() => Future.wait([load(), _loadPositions()]);

  Future<void> _loadPositions() async {
    try {
      final positions = await _repository.positions();
      _emit(state.copyWith(serverPositions: positions));
    } catch (_) {}
  }

  Future<void> load({int limit = adminUsersPageSize}) async {
    final request = ++_request;
    _emit(state.copyWith(loading: true, loadingMore: false, error: () => null));
    try {
      final page = await _repository.users(state.filter, skip: 0, limit: limit);
      if (request != _request) return;
      _emit(
        state.copyWith(
          users: page.items,
          total: page.total,
          summary: page.summary,
          loading: false,
        ),
      );
    } catch (e) {
      if (request != _request) return;
      _emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> loadMore() async {
    if (state.loading ||
        state.loadingMore ||
        state.error != null ||
        !state.hasMore) {
      return;
    }
    final request = _request;
    _emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repository.users(
        state.filter,
        skip: state.users.length,
        limit: adminUsersPageSize,
      );
      if (request != _request) return;
      final known = {for (final user in state.users) user.id};
      final users = [
        ...state.users,
        for (final user in page.items)
          if (!known.contains(user.id)) user,
      ];
      _emit(
        state.copyWith(
          users: users,
          total: page.items.isEmpty ? users.length : page.total,
          summary: page.summary,
          loadingMore: false,
        ),
      );
    } catch (e) {
      if (request != _request) return;
      _emit(state.copyWith(loadingMore: false, error: () => userErrorText(e)));
    }
  }

  void search(String query) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDelay, () {
      if (isClosed || query.trim() == state.filter.query) return;
      _apply(
        AdminUsersFilter(
          query: query.trim(),
          role: state.filter.role,
          includeArchived: state.filter.includeArchived,
        ),
      );
    });
  }

  void filterBy({required String? role, required bool includeArchived}) =>
      _apply(
        AdminUsersFilter(
          query: state.filter.query,
          role: role,
          includeArchived: includeArchived,
        ),
      );

  void _apply(AdminUsersFilter filter) {
    if (filter == state.filter) return;
    _emit(state.copyWith(filter: filter));
    unawaited(load());
  }

  Future<void> refresh() =>
      load(limit: min(max(state.users.length, adminUsersPageSize), _maxReload));

  Future<String?> _change(
    AdminUser user,
    String? problem,
    Future<void> Function() request,
  ) async {
    if (problem != null) return problem;
    if (state.busy.contains(user.id)) return 'Предыдущее изменение сохраняется';
    _emit(state.copyWith(busy: {...state.busy, user.id}));
    try {
      await request();
    } catch (e) {
      return userErrorText(e);
    } finally {
      _emit(state.copyWith(busy: {...state.busy}..remove(user.id)));
    }
    await refresh();
    return null;
  }

  Future<String?> setRole(AdminUser user, String role) async {
    final error = await _change(
      user,
      roleChangeProblem(access, user, role),
      () => _repository.setRole(user.id, role),
    );
    final ownRoleChanged =
        user.id == access.userId || (access.mainAdmin && isMainAdmin(role));
    if (error == null && ownRoleChanged) onOwnRoleChanged?.call();
    return error;
  }

  Future<String?> setTimeTrackingRole(AdminUser user, TimeTrackingRole role) =>
      _change(
        user,
        userChangeProblem(access, user) ?? ttRoleChangeProblem(user, role),
        () => _repository.setTimeTrackingRole(user.id, role),
      );

  Future<String?> setPosition(AdminUser user, String? position) => _change(
    user,
    userChangeProblem(access, user) ?? positionChangeProblem(user, position),
    () => _repository.setPosition(user.id, position),
  );

  Future<String?> setBlocked(AdminUser user, bool blocked) => _change(
    user,
    userChangeProblem(access, user),
    () => _repository.setBlocked(user.id, blocked),
  );

  Future<String?> setArchived(AdminUser user, bool archived) => _change(
    user,
    userChangeProblem(access, user),
    () => _repository.setArchived(user.id, archived),
  );
}
