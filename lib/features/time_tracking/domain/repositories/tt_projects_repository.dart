import '../entities/tt_duplicates.dart';
import '../entities/tt_projects.dart';

abstract class TtProjectsRepository {
  Future<List<ClientInfo>> clients();
  Future<ClientInfo> createClient(ClientDraft draft);
  Future<ClientInfo> updateClient(String id, ClientDraft draft);
  Future<void> setClientArchived(String id, bool archived);
  Future<void> deleteClient(String id);
  Future<List<ClientContact>> contacts(String clientId);
  Future<void> saveContact(String clientId, ClientContact contact);
  Future<void> deleteContact(String clientId, String contactId);

  Future<List<ProjectInfo>> projects();
  Future<ProjectInfo> project(String clientId, String projectId);
  Stream<Map<String, ProjectBudgetUse>> budgets(List<String> projectIds);
  Future<ProjectInfo> createProject(
    String clientId,
    ProjectForm form, {
    required List<NewProjectMember> members,
    required List<String> tasks,
  });
  Future<ProjectInfo> updateProject(ProjectInfo project, ProjectForm form);
  Future<void> setProjectArchived(ProjectInfo project, bool archived);
  Future<void> setProjectPaused(ProjectInfo project, bool paused);
  Future<void> deleteProject(ProjectInfo project);
  Future<ProjectInfo> duplicateProject(
    ProjectInfo project,
    List<int> memberIds,
  );

  Future<List<ProjectMember>> members(String projectId);
  Future<void> addMember(String projectId, int userId, {double? rate});
  Future<void> removeMember(String projectId, int userId);

  Future<bool?> flatRegistration(ProjectInfo project);
  Future<void> setFlatRegistration(ProjectInfo project, bool flat);

  Future<ProjectDashboard?> dashboard(
    ProjectInfo project, {
    required String from,
    required String to,
  });

  Future<List<DuplicateGroup>> duplicates(
    ProjectRef project, {
    required String from,
    required String to,
  });
  Future<ArchiveResult> archiveDuplicates(
    ProjectRef project,
    List<(DuplicateGroup, DuplicateEntry)> entries,
  );
  Future<List<ArchivedEntry>> archivedEntries(ProjectRef project);
  Future<void> restoreEntry(ProjectRef project, String archiveId);
}
