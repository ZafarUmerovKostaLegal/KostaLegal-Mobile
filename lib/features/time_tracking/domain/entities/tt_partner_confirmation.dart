import 'tt_report_models.dart';

class TtPartnerSignature {
  const TtPartnerSignature({
    required this.partnerId,
    required this.confirmedAt,
  });

  final int partnerId;
  final String confirmedAt;
}

class TtReportComment {
  const TtReportComment({
    required this.id,
    required this.authorId,
    required this.text,
    required this.createdAt,
    this.updatedAt = '',
  });

  final String id;
  final int authorId;
  final String text;
  final String createdAt;
  final String updatedAt;
}

class TtPartnerConfirmation {
  const TtPartnerConfirmation({
    required this.id,
    required this.title,
    required this.status,
    required this.dateFrom,
    required this.dateTo,
    this.projectId = '',
    this.projectName = '',
    this.clientName = '',
    this.priority = TtReviewPriority.yellow,
    this.submittedBy = 0,
    this.requiredPartnerIds = const [],
    this.pendingPartnerIds = const [],
    this.signatures = const [],
    this.commentsCount = 0,
    this.lastComment,
    this.entryCount,
    this.isEmpty = false,
    this.invoiceId = '',
    this.snapshotId = '',
    this.createdAt = '',
    this.updatedAt = '',
  });

  final String id;
  final String title;
  final String status;
  final String dateFrom;
  final String dateTo;
  final String projectId;
  final String projectName;
  final String clientName;
  final TtReviewPriority priority;
  final int submittedBy;
  final List<int> requiredPartnerIds;
  final List<int> pendingPartnerIds;
  final List<TtPartnerSignature> signatures;
  final int commentsCount;
  final TtReportComment? lastComment;
  final int? entryCount;
  final bool isEmpty;
  final String invoiceId;
  final String snapshotId;
  final String createdAt;
  final String updatedAt;

  bool get isFullyConfirmed => status == 'fully_confirmed';

  List<int> get partnerIds => {
    for (final s in signatures) s.partnerId,
    ...requiredPartnerIds,
    ...pendingPartnerIds,
  }.toList();

  TtPartnerSignature? signatureOf(int userId) {
    for (final s in signatures) {
      if (s.partnerId == userId) return s;
    }
    return null;
  }

  String get displayTitle {
    if (projectName.isNotEmpty) return projectName;
    if (title.isNotEmpty) return title;
    return 'Отчёт';
  }

  TtPartnerConfirmation withComments(List<TtReportComment> comments) =>
      TtPartnerConfirmation(
        id: id,
        title: title,
        status: status,
        dateFrom: dateFrom,
        dateTo: dateTo,
        projectId: projectId,
        projectName: projectName,
        clientName: clientName,
        priority: priority,
        submittedBy: submittedBy,
        requiredPartnerIds: requiredPartnerIds,
        pendingPartnerIds: pendingPartnerIds,
        signatures: signatures,
        commentsCount: comments.length,
        lastComment: comments.isEmpty ? null : comments.last,
        entryCount: entryCount,
        isEmpty: isEmpty,
        invoiceId: invoiceId,
        snapshotId: snapshotId,
        createdAt: createdAt,
        updatedAt: updatedAt,
      );
}

class TtPriorityCounts {
  const TtPriorityCounts({
    this.all = 0,
    this.red = 0,
    this.yellow = 0,
    this.green = 0,
  });

  final int all;
  final int red;
  final int yellow;
  final int green;

  int of(TtReviewPriority? priority) => switch (priority) {
    null => all,
    TtReviewPriority.red => red,
    TtReviewPriority.yellow => yellow,
    TtReviewPriority.green => green,
  };
}

class TtPendingPage {
  const TtPendingPage({
    required this.items,
    this.page = 1,
    this.pageSize = 50,
    this.total = 0,
    this.counts,
  });

  final List<TtPartnerConfirmation> items;
  final int page;
  final int pageSize;
  final int total;
  final TtPriorityCounts? counts;

  bool get hasMore => page * pageSize < total;
}
