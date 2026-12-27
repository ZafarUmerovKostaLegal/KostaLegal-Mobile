import '../entities/tt_partner_confirmation.dart';
import '../entities/tt_report_models.dart';
import '../entities/tt_review_event.dart';

abstract interface class TtReportsRepository {
  Future<List<TtPendingReport>> listPending();

  Future<TtPartnerConfirmation> confirm(String id);

  Future<TtPartnerConfirmation> submitPreview({
    required String projectId,
    required String dateFrom,
    required String dateTo,
  });

  Future<TtReportPage> fetchReport(TtReportQuery query);

  Future<TtReportFile> exportReport(TtReportQuery query, TtExportFormat format);

  Future<List<TtReportFilterUser>> listFilterUsers();

  Future<TtPendingPage> listPendingConfirmations({
    bool allScope = false,
    TtReviewPriority? priority,
    int page = 1,
    int pageSize = 50,
  });

  Future<List<TtPartnerConfirmation>> listConfirmedConfirmations({
    String? dateFrom,
    String? dateTo,
    String? before,
  });

  Future<void> deleteConfirmation(String id);

  Future<void> setPriority(String id, TtReviewPriority priority);

  Future<void> revokeSignature(String id, int partnerId);

  Future<List<TtReviewEvent>> listHistory(String id);

  Future<List<TtReportComment>> listComments(String id);

  Future<TtReportComment> addComment(String id, String text);

  Future<TtReportComment> editComment(String id, String commentId, String text);

  Future<Map<String, String>> listScopeNames(String projectId);

  Future<void> saveScopeName(String projectId, String color, String name);

  Future<void> setEntryColor({
    required int authUserId,
    required String entryId,
    String? color,
  });

  Future<void> releaseEntry({required int authUserId, required String entryId});
}

abstract interface class TtOverviewRepository {
  Future<List<TtUser>> listUsers();
}

class TtPendingReport {
  const TtPendingReport({
    required this.id,
    required this.title,
    required this.status,
    required this.dateFrom,
    required this.dateTo,
  });

  final String id;
  final String title;
  final String status;
  final String dateFrom;
  final String dateTo;
}

class TtUser {
  const TtUser({
    required this.id,
    required this.name,
    required this.email,
    this.capacity,
    this.blocked = false,
  });

  final int id;
  final String name;
  final String email;
  final double? capacity;
  final bool blocked;

  String get label => name.trim().isEmpty ? email : name.trim();
}
