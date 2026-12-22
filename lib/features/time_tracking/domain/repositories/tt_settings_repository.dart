import '../entities/tt_catalog.dart';

abstract class TtSettingsRepository {
  Future<List<TtClient>> listClients({bool includeArchived = false});
  Future<List<TtProject>> listProjects(String clientId);
  Future<List<TtTask>> listTasks(String clientId, String projectId);
  Future<TtTask> createTask(
    String clientId,
    String projectId,
    CreateTtTaskInput input,
  );
  Future<TtTask> patchTask(
    String clientId,
    String projectId,
    String taskId,
    PatchTtTaskInput input,
  );
  Future<void> deleteTask(String clientId, String projectId, String taskId);

  Future<List<TtExpenseCategory>> listExpenseCategories(
    String clientId, {
    bool includeArchived = false,
  });
  Future<TtExpenseCategory> createExpenseCategory(
    String clientId,
    CreateTtExpenseCategoryInput input,
  );
  Future<TtExpenseCategory> patchExpenseCategory(
    String clientId,
    String categoryId,
    PatchTtExpenseCategoryInput input,
  );
  Future<void> deleteExpenseCategory(String clientId, String categoryId);

  Future<List<TtTeam>> listTeams({bool includeArchived = false});
  Future<TtTeam> createTeam(CreateTtTeamInput input);
  Future<TtTeam> patchTeam(String teamId, PatchTtTeamInput input);
  Future<void> deleteTeam(String teamId);

  Future<List<TtOrgUser>> listOrgUsers();
}
