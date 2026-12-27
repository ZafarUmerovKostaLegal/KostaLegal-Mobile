import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../admin/domain/admin_models.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../../domain/tt_projects_logic.dart';
import '../projects_env.dart';

class TtCatalogState extends Equatable {
  const TtCatalogState({
    this.loading = true,
    this.error,
    this.clients = const [],
    this.projects = const [],
    this.partners = const [],
    this.budgets = const {},
  });

  final bool loading;
  final String? error;
  final List<ClientInfo> clients;
  final List<ProjectInfo> projects;
  final List<AdminPartner> partners;
  final Map<String, ProjectBudgetUse> budgets;

  Map<String, String> get clientNames => {
    for (final client in clients) client.id: client.name,
  };

  ClientInfo? client(String id) {
    for (final client in clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  List<ProjectInfo> projectsOf(String clientId) => [
    for (final project in projects)
      if (project.clientId == clientId) project,
  ];

  TtCatalogState copyWith({
    bool? loading,
    String? Function()? error,
    List<ClientInfo>? clients,
    List<ProjectInfo>? projects,
    List<AdminPartner>? partners,
    Map<String, ProjectBudgetUse>? budgets,
  }) => TtCatalogState(
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    clients: clients ?? this.clients,
    projects: projects ?? this.projects,
    partners: partners ?? this.partners,
    budgets: budgets ?? this.budgets,
  );

  @override
  List<Object?> get props => [
    loading,
    error,
    clients,
    projects,
    partners,
    budgets,
  ];
}

class TtCatalogCubit extends Cubit<TtCatalogState> {
  TtCatalogCubit(this._env, {this.withBudgets = false})
    : super(const TtCatalogState());

  final ProjectsEnv _env;
  final bool withBudgets;
  final _requested = <String>{};
  ProjectState? _shown = ProjectState.active;
  int _request = 0;

  TtProjectsRepository get _repository => _env.repository;

  Future<void> load() async {
    final request = ++_request;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final clients = _repository.clients();
      final projects = _repository.projects();
      final partners = withBudgets ? _partners() : Future.value(state.partners);
      await Future.wait<Object?>([clients, projects, partners]);
      final next = state.copyWith(
        loading: false,
        clients: await clients,
        projects: await projects,
        partners: await partners,
      );
      if (isClosed || request != _request) return;
      _requested.clear();
      emit(next);
      await _loadBudgets();
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<List<AdminPartner>> _partners() async {
    try {
      return await _env.admin.partners();
    } catch (_) {
      return state.partners;
    }
  }

  Future<void> show(ProjectState? shown) async {
    _shown = shown;
    await _loadBudgets();
  }

  Future<void> _loadBudgets() async {
    if (!withBudgets) return;
    final now = _env.now();
    final ids = [
      for (final project in state.projects)
        if ((_shown == null || projectState(project, now) == _shown) &&
            _requested.add(project.id))
          project.id,
    ];
    if (ids.isEmpty) return;
    try {
      await for (final part in _repository.budgets(ids)) {
        if (isClosed) return;
        emit(state.copyWith(budgets: {...state.budgets, ...part}));
      }
    } catch (_) {
      _requested.removeAll(ids);
    }
  }

  Future<String?> _change(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      return userErrorText(e);
    }
    if (!isClosed) await load();
    return null;
  }

  Future<String?> saveClient(ClientDraft draft, {String? id}) => _change(
    () => id == null
        ? _repository.createClient(draft)
        : _repository.updateClient(id, draft),
  );

  Future<String?> setClientArchived(String id, bool archived) =>
      _change(() => _repository.setClientArchived(id, archived));

  Future<String?> deleteClient(String id) =>
      _change(() => _repository.deleteClient(id));

  Future<List<ClientContact>> contacts(String clientId) =>
      _repository.contacts(clientId);

  Future<String?> saveContact(String clientId, ClientContact contact) =>
      _change(() => _repository.saveContact(clientId, contact));

  Future<String?> deleteContact(String clientId, String contactId) =>
      _change(() => _repository.deleteContact(clientId, contactId));
}
