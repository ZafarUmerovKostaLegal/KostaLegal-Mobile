import 'corr_letter.dart';
import 'corr_models.dart';

abstract interface class CorrRepository {
  Future<CorrPage> list(Map<String, String> query);

  Future<CorrStats> stats();

  Future<CorrDocument> document(String id);

  Future<List<CorrPerson>> partners();

  Future<List<CorrPerson>> colleagues();

  Future<CorrDocument> registerIncoming(CorrDraft draft);

  Future<CorrDocument> registerOutgoing(CorrDraft draft);

  Future<CorrDocument> createDraft(CorrDraft draft);

  Future<CorrDocument> updateDraft(String id, CorrDraft draft);

  Future<CorrContent> letterFile(CorrLetter letter);

  Future<CorrDocument> attachLetter(String id, CorrLetter letter);

  Future<CorrDocument> submitReview(String id, int partnerId);

  Future<CorrDocument> approve(String id);

  Future<CorrDocument> reject(String id, String reason);

  Future<CorrDocument> acknowledge(String id);

  Future<void> archive(String id);

  Future<void> delete(String id);

  Future<List<CorrComment>> comments(String id);

  Future<CorrComment> addComment(String id, String text);

  Future<CorrDocument> upload(String id, CorrLocalFile file, CorrFileKind kind);

  Future<CorrContent> download(String id, CorrFile file);

  Future<CorrContent> preview(String id, CorrFile file);
}
