import '../../domain/entities/tt_catalog.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../datasources/tt_settings_remote_data_source.dart';

class TtSettingsRepositoryImpl implements TtSettingsRepository {
  TtSettingsRepositoryImpl({required TtSettingsRemoteDataSource remote})
    : _remote = remote;

  final TtSettingsRemoteDataSource _remote;

  @override
  Future<List<TtClient>> listClients({bool includeArchived = false}) =>
      _remote.listClients(includeArchived: includeArchived);

  @override
  Future<List<TtProject>> listProjects(String clientId) =>
      _remote.listProjects(clientId);

  @override
  Future<List<TtTask>> listTasks(String clientId, String projectId) =>
      _remote.listTasks(clientId, projectId);

  @override
  Future<TtTask> createTask(
    String clientId,
    String projectId,
    CreateTtTaskInput input,
  ) => _remote.createTask(clientId, projectId, input);

  @override
  Future<TtTask> patchTask(
    String clientId,
    String projectId,
    String taskId,
    PatchTtTaskInput input,
  ) => _remote.patchTask(clientId, projectId, taskId, input);

  @override
  Future<void> deleteTask(String clientId, String projectId, String taskId) =>
      _remote.deleteTask(clientId, projectId, taskId);

  @override
  Future<List<TtExpenseCategory>> listExpenseCategories(
    String clientId, {
    bool includeArchived = false,
  }) =>
      _remote.listExpenseCategories(clientId, includeArchived: includeArchived);

  @override
  Future<TtExpenseCategory> createExpenseCategory(
    String clientId,
    CreateTtExpenseCategoryInput input,
  ) => _remote.createExpenseCategory(clientId, input);

  @override
  Future<TtExpenseCategory> patchExpenseCategory(
    String clientId,
    String categoryId,
    PatchTtExpenseCategoryInput input,
  ) => _remote.patchExpenseCategory(clientId, categoryId, input);

  @override
  Future<void> deleteExpenseCategory(String clientId, String categoryId) =>
      _remote.deleteExpenseCategory(clientId, categoryId);

  @override
  Future<List<TtTeam>> listTeams({bool includeArchived = false}) =>
      _remote.listTeams(includeArchived: includeArchived);

  @override
  Future<TtTeam> createTeam(CreateTtTeamInput input) =>
      _remote.createTeam(input);

  @override
  Future<TtTeam> patchTeam(String teamId, PatchTtTeamInput input) =>
      _remote.patchTeam(teamId, input);

  @override
  Future<void> deleteTeam(String teamId) => _remote.deleteTeam(teamId);

  @override
  Future<List<TtOrgUser>> listOrgUsers() => _remote.listOrgUsers();
}
