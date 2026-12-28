import 'file_admin_models.dart';
import 'file_models.dart';

abstract class FilesAccessRepository {
  Future<List<StaffPerson>> staff();
  Future<Map<String, MatterRisk>> overview();
  Future<MatterSecurity> security(String matterId);
  Future<FolderAccess> folder(String id);
  Future<DocumentAccess> document(String id);
  Future<void> putRule(AccessScope scope, RuleInput rule);
  Future<void> dropRule(AccessScope scope, int userId);
  Future<void> inherit(String folderId, {required bool on});
  Future<void> restrict(String documentId, {required bool on});
  Future<ClientMatrix> clientMatrix(String clientId);
  Future<MatterMatrix> matterMatrix(String matterId);
}

abstract class FilesAdminRepository {
  Future<AuditPage> audit(AuditFilter filter, {int limit, int offset});
  Future<MonitoringPass> unlock(String password);
  Future<FilesStats> stats(String token);
  Future<void> rebuildTree(String token);
  Future<int> erase(TrashItem item);
  Future<AddinReport> addins();
  Future<MailRules> mailRules();
  Future<void> saveMailRule(MailRuleDraft draft);
  Future<void> switchMailRule(String id, {required bool on});
  Future<void> deleteMailRule(String id);
  Future<void> autofile({required bool on});
  Future<FolderTemplate> template();
  Future<void> saveTemplate(List<String> folders);
  Future<void> resetTemplate();
  Future<List<DuplicateGroup>> duplicates(String matterId);
  Future<MailOrganized> organizeMail(String matterId, String folderId);
  Future<AttachmentSaved> saveAttachment(
    String documentId,
    int index,
    String? folderId,
  );
}
