import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/domain/admin_models.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../projects_env.dart';

class ProjectPeriod extends Equatable {
  const ProjectPeriod(this.from, this.to, [this.span]);

  factory ProjectPeriod.of(PeriodSpan span, DateTime now) {
    final (from, to) = periodRange(now, span);
    return ProjectPeriod(from, to, span);
  }

  final String from;
  final String to;
  final PeriodSpan? span;

  @override
  List<Object?> get props => [from, to, span];
}

class TtProjectState extends Equatable {
  const TtProjectState({
    required this.period,
    this.loading = true,
    this.error,
    this.project,
    this.client = '',
    this.dashboard,
    this.dashboardLoading = false,
    this.dashboardError,
    this.busy = false,
  });

  final ProjectPeriod period;
  final bool loading;
  final String? error;
  final ProjectInfo? project;
  final String client;
  final ProjectDashboard? dashboard;
  final bool dashboardLoading;
  final String? dashboardError;
  final bool busy;

  TtProjectState copyWith({
    ProjectPeriod? period,
    bool? loading,
    String? Function()? error,
    ProjectInfo? project,
    String? client,
    ProjectDashboard? Function()? dashboard,
    bool? dashboardLoading,
    String? Function()? dashboardError,
    bool? busy,
  }) => TtProjectState(
    period: period ?? this.period,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    project: project ?? this.project,
    client: client ?? this.client,
    dashboard: dashboard == null ? this.dashboard : dashboard(),
    dashboardLoading: dashboardLoading ?? this.dashboardLoading,
    dashboardError: dashboardError == null
        ? this.dashboardError
        : dashboardError(),
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => [
    period,
    loading,
    error,
    project,
    client,
    dashboard,
    dashboardLoading,
    dashboardError,
    busy,
  ];
}

class TtProjectCubit extends Cubit<TtProjectState> {
  TtProjectCubit(this._env, {required this.projectId, this.clientId})
    : super(
        TtProjectState(period: ProjectPeriod.of(PeriodSpan.month, _env.now())),
      );

  final ProjectsEnv _env;
  final String projectId;
  final String? clientId;
  int _request = 0;

  TtProjectsRepository get _repository => _env.repository;

  Future<ProjectInfo> _find() async {
    final known = state.project?.clientId ?? clientId;
    if (known != null) return _repository.project(known, projectId);
    for (final project in await _repository.projects()) {
      if (project.id == projectId) {
        return _repository.project(project.clientId, projectId);
      }
    }
    throw const ServerException('Проект не найден: возможно, его уже удалили');
  }

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final project = await _find();
      final client = await _clientName(project.clientId);
      if (isClosed) return;
      emit(state.copyWith(loading: false, project: project, client: client));
      await _loadDashboard();
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<String> _clientName(String id) async {
    try {
      for (final client in await _repository.clients()) {
        if (client.id == id) return client.name;
      }
    } catch (_) {}
    return state.client;
  }

  Future<void> _loadDashboard() async {
    final project = state.project;
    if (project == null) return;
    final request = ++_request;
    emit(state.copyWith(dashboardLoading: true, dashboardError: () => null));
    try {
      final dashboard = await _repository.dashboard(
        project,
        from: state.period.from,
        to: state.period.to,
      );
      if (isClosed || request != _request) return;
      emit(state.copyWith(dashboardLoading: false, dashboard: () => dashboard));
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(
        state.copyWith(
          dashboardLoading: false,
          dashboard: () => null,
          dashboardError: () => userErrorText(e),
        ),
      );
    }
  }

  Future<void> setPeriod(ProjectPeriod period) async {
    emit(state.copyWith(period: period));
    await _loadDashboard();
  }

  Future<String?> _change(
    Future<void> Function(ProjectInfo project) action, {
    bool reload = true,
  }) async {
    final project = state.project;
    if (project == null || state.busy) return null;
    emit(state.copyWith(busy: true));
    String? error;
    try {
      await action(project);
      if (reload) {
        final fresh = await _find();
        if (!isClosed) emit(state.copyWith(project: fresh));
      }
    } catch (e) {
      error = userErrorText(e);
    }
    if (!isClosed) emit(state.copyWith(busy: false));
    return error;
  }

  Future<String?> setArchived(bool archived) =>
      _change((project) => _repository.setProjectArchived(project, archived));

  Future<String?> setPaused(bool paused) =>
      _change((project) => _repository.setProjectPaused(project, paused));

  Future<String?> delete() => _change(_repository.deleteProject, reload: false);

  Future<(ProjectInfo?, String?)> duplicate() async {
    ProjectInfo? copy;
    final error = await _change((project) async {
      final members = project.projectRateMode
          ? await _repository.members(project.id)
          : const <ProjectMember>[];
      copy = await _repository.duplicateProject(project, [
        for (final member in members)
          if (member.active) member.id,
      ]);
    }, reload: false);
    return (copy, error);
  }
}
