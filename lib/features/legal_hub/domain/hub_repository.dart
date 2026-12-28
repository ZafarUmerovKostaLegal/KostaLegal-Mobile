import 'hub_layout.dart';
import 'hub_models.dart';

abstract interface class HubRepository {
  Future<List<HubTask>> tasks();

  Future<HubBoard> board();

  Future<HubLayout> saveLayout(HubLayout layout);

  Future<List<HubColumn>> saveColumns(List<HubColumn> columns);

  Future<List<HubTeam>> teams();

  Future<HubStats> stats();

  Future<List<HubMatter>> matters();

  Future<List<HubPerson>> colleagues();

  Future<HubDay> day(DateTime day);

  Future<HubTask> create(HubDraft draft);

  Future<HubDetail> detail(String id);

  Future<HubTask> patch(String id, HubPatch patch);

  Future<HubDetail> act(
    String id,
    HubAction action, {
    String comment = '',
    int? userId,
  });

  Future<HubDetail> remind(String id);

  Future<HubDetail> comment(String id, String text);

  Future<HubDetail> upload(
    String id,
    List<HubLocalFile> files, {
    String checkId = '',
    String commentId = '',
  });

  Future<void> deleteFile(String id, String fileId);

  Future<HubContent> download(String id, HubFile file);

  Future<HubArchive> archive(String id, HubFile file);

  Future<HubContent> archiveEntry(
    String id,
    HubFile file,
    HubArchiveEntry entry,
  );

  Future<HubDetail> addCheck(String id, String label);

  Future<HubDetail> patchCheck(
    String id,
    String checkId, {
    bool? done,
    String? label,
  });

  Future<HubDetail> deleteCheck(String id, String checkId);

  Future<HubDetail> addNote(String id, String checkId, String text);

  Future<HubDetail> deleteNote(String id, String checkId, String noteId);

  Future<void> grantAccess(String teamId, HubPerson person, DateTime until);

  Future<void> revokeAccess(String teamId, String grantId);
}
