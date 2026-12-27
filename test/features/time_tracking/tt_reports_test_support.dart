import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/expenses/domain/repositories/expenses_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_catalog.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_partner_confirmation.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_filters.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_review_event.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/time_tracking_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_admin_repositories.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_report_prefs.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_settings_repository.dart';

final reportsToday = DateTime(2026, 12, 18);

const reportsPartner = User(
  id: 1,
  email: 'partner@example.com',
  displayName: 'Анна Партнёр',
  role: 'Партнёр',
  position: 'Партнер',
  timeTrackingRole: 'manager',
);

const reportsEmployee = User(
  id: 5,
  email: 'employee@example.com',
  displayName: 'Олег Юрист',
  role: 'Сотрудник',
  timeTrackingRole: 'user',
);

const reportUsers = [
  TtReportFilterUser(
    id: 1,
    displayName: 'Анна Партнёр',
    email: 'partner@example.com',
  ),
  TtReportFilterUser(
    id: 2,
    displayName: 'Борис Юрист',
    email: 'boris@example.com',
  ),
  TtReportFilterUser(
    id: 3,
    displayName: 'Вера Партнёр',
    email: 'vera@example.com',
  ),
];

TtReportEntry reportEntry(
  String id, {
  int userId = 2,
  String name = 'Борис Юрист',
  String date = '2026-12-16',
  double hours = 2,
  double amount = 400,
  bool billable = true,
  bool voided = false,
  String note = 'Подготовка позиции по делу',
  String task = 'Анализ документов',
  String color = '',
  String projectId = 'p1',
}) => TtReportEntry(
  key: id,
  id: id,
  authUserId: userId,
  employeeName: name,
  workDate: date,
  hours: hours,
  billableHours: billable ? hours : 0,
  amount: billable ? amount : 0,
  rate: 200,
  currency: 'USD',
  isBillable: billable,
  isVoided: voided,
  projectId: projectId,
  projectName: 'Сделка Альфа',
  clientId: 'k1',
  clientName: 'Акме Групп',
  taskId: 't1',
  taskName: task,
  note: note,
  scopeColor: color,
);

TtReportRow reportRow({
  String id = 'p1',
  String title = 'Сделка Альфа',
  List<TtReportEntry>? entries,
}) => TtReportRow(
  title: title,
  subtitle: 'Акме Групп',
  projectId: id,
  clientId: 'k1',
  currency: 'USD',
  totalHours: 10,
  billableHours: 8,
  billableAmount: 1600,
  users: [
    TtReportUserBreakdown(
      userId: 2,
      name: 'Борис Юрист',
      hours: 6,
      amount: 1200,
      currency: 'USD',
      entries: entries ?? [reportEntry('$id-e1')],
      entriesTotal: 1,
    ),
  ],
);

TtPartnerConfirmation confirmation(
  String id, {
  String projectId = 'p1',
  String name = 'Сделка Альфа',
  String status = 'pending',
  String from = '2026-12-01',
  String to = '2026-12-31',
  List<int> signed = const [],
  List<int> waiting = const [1],
  String invoiceId = '',
  String snapshotId = '',
  int submittedBy = 2,
  TtReviewPriority priority = TtReviewPriority.yellow,
  int comments = 0,
}) => TtPartnerConfirmation(
  id: id,
  title: name,
  projectName: name,
  projectId: projectId,
  clientName: 'Акме Групп',
  status: status,
  dateFrom: from,
  dateTo: to,
  priority: priority,
  submittedBy: submittedBy,
  requiredPartnerIds: [...signed, ...waiting],
  pendingPartnerIds: waiting,
  signatures: [
    for (final p in signed)
      TtPartnerSignature(partnerId: p, confirmedAt: '2026-12-17T09:30:00Z'),
  ],
  commentsCount: comments,
  invoiceId: invoiceId,
  snapshotId: snapshotId,
  createdAt: '2026-12-16T09:00:00Z',
);

class FakeReports implements TtReportsRepository {
  List<TtReportRow> rows = [reportRow()];
  int pages = 1;
  List<TtPartnerConfirmation> pending = [];
  List<TtPartnerConfirmation> confirmed = [];
  List<TtReportFilterUser> users = reportUsers;
  Map<String, List<TtReportComment>> comments = {};
  Map<String, String> scopes = {};
  Object? reportError;
  Object? actionError;
  final queries = <TtReportQuery>[];
  final pendingCalls = <({bool all, TtReviewPriority? priority, int page})>[];
  final confirmedCalls = <({String? from, String? to, String? before})>[];
  final exports = <(TtReportQuery, TtExportFormat)>[];
  final calls = <String>[];

  void _act(String call) {
    calls.add(call);
    if (actionError case final error?) throw error;
  }

  @override
  Future<TtReportPage> fetchReport(TtReportQuery query) async {
    queries.add(query);
    if (reportError case final error?) throw error;
    return TtReportPage(
      rows: rows,
      page: query.page,
      totalPages: pages,
      totalEntries: rows.length * pages,
      nextPage: query.page < pages ? query.page + 1 : null,
      totals: const TtReportTotals(
        totalHours: 10,
        billableHours: 8,
        byCurrency: [
          TtReportCurrencyBucket(currency: 'USD', billableAmount: 1600),
        ],
      ),
    );
  }

  @override
  Future<TtReportFile> exportReport(
    TtReportQuery query,
    TtExportFormat format,
  ) async {
    exports.add((query, format));
    if (actionError case final error?) throw error;
    return TtReportFile(name: 'report.${format.apiValue}', bytes: const [1]);
  }

  @override
  Future<List<TtReportFilterUser>> listFilterUsers() async => users;

  @override
  Future<List<TtPendingReport>> listPending() async => const [];

  @override
  Future<TtPendingPage> listPendingConfirmations({
    bool allScope = false,
    TtReviewPriority? priority,
    int page = 1,
    int pageSize = 50,
  }) async {
    pendingCalls.add((all: allScope, priority: priority, page: page));
    final found = [
      for (final item in pending)
        if (priority == null || item.priority == priority) item,
    ];
    return TtPendingPage(
      items: found,
      page: page,
      pageSize: pageSize,
      total: found.length,
      counts: TtPriorityCounts(
        all: pending.length,
        red: pending.where((c) => c.priority == TtReviewPriority.red).length,
      ),
    );
  }

  @override
  Future<List<TtPartnerConfirmation>> listConfirmedConfirmations({
    String? dateFrom,
    String? dateTo,
    String? before,
  }) async {
    confirmedCalls.add((from: dateFrom, to: dateTo, before: before));
    return [...confirmed];
  }

  @override
  Future<TtPartnerConfirmation> confirm(String id) async {
    _act('confirm $id');
    final item = pending.firstWhere((c) => c.id == id);
    pending = [...pending]..remove(item);
    final done = confirmation(
      id,
      status: 'fully_confirmed',
      signed: const [1],
      waiting: const [],
    );
    confirmed = [...confirmed, done];
    return done;
  }

  @override
  Future<TtPartnerConfirmation> submitPreview({
    required String projectId,
    required String dateFrom,
    required String dateTo,
  }) async {
    _act('submit $projectId $dateFrom $dateTo');
    final item = confirmation(
      'new',
      projectId: projectId,
      from: dateFrom,
      to: dateTo,
    );
    pending = [...pending, item];
    return item;
  }

  @override
  Future<void> deleteConfirmation(String id) async {
    _act('delete $id');
    pending = [...pending]..removeWhere((c) => c.id == id);
    confirmed = [...confirmed]..removeWhere((c) => c.id == id);
  }

  @override
  Future<void> setPriority(String id, TtReviewPriority priority) async =>
      _act('priority $id ${priority.name}');

  @override
  Future<void> revokeSignature(String id, int partnerId) async =>
      _act('revoke $id $partnerId');

  List<TtReviewEvent> history = const [];

  @override
  Future<List<TtReviewEvent>> listHistory(String id) async {
    _act('history $id');
    return history;
  }

  @override
  Future<List<TtReportComment>> listComments(String id) async =>
      comments[id] ?? const [];

  @override
  Future<TtReportComment> addComment(String id, String text) async {
    _act('comment $id $text');
    return TtReportComment(
      id: 'c-new',
      authorId: 1,
      text: text,
      createdAt: '2026-12-18T10:00:00Z',
    );
  }

  @override
  Future<TtReportComment> editComment(
    String id,
    String commentId,
    String text,
  ) async {
    _act('edit $id $commentId $text');
    return TtReportComment(
      id: commentId,
      authorId: 1,
      text: text,
      createdAt: '2026-12-18T10:00:00Z',
      updatedAt: '2026-12-18T11:00:00Z',
    );
  }

  @override
  Future<Map<String, String>> listScopeNames(String projectId) async => scopes;

  @override
  Future<void> saveScopeName(
    String projectId,
    String color,
    String name,
  ) async => _act('scope $projectId $color $name');

  @override
  Future<void> setEntryColor({
    required int authUserId,
    required String entryId,
    String? color,
  }) async => _act('color $authUserId $entryId $color');

  @override
  Future<void> releaseEntry({
    required int authUserId,
    required String entryId,
  }) async => _act('release $authUserId $entryId');
}

class FakeTracking extends Fake implements TimeTrackingRepository {
  List<TimesheetProjectOption> projects = const [
    TimesheetProjectOption(
      id: 'p1',
      name: 'Сделка Альфа',
      clientName: 'Акме Групп',
      clientId: 'k1',
    ),
  ];
  Failure? failure;
  bool failDelete = false;
  final calls = <String>[];
  final created = <CreateTimeEntryParams>[];
  final patched = <PatchTimeEntryParams>[];

  @override
  Future<Either<Failure, List<TimesheetProjectOption>>> loadTimesheetProjects({
    required int authUserId,
    bool includeClosed = true,
  }) async {
    calls.add('projects $authUserId');
    return Right(projects);
  }

  @override
  Future<Either<Failure, List<TtTask>>> listProjectTasks({
    required String clientId,
    required String projectId,
  }) async => const Right([]);

  @override
  Future<Either<Failure, TimeEntry>> createEntry({
    required int authUserId,
    required CreateTimeEntryParams params,
  }) async {
    calls.add('create $authUserId');
    created.add(params);
    if (failure case final failure?) return Left(failure);
    return Right(
      TimeEntry(
        id: 'copy',
        authUserId: authUserId,
        workDate: params.workDate,
        durationSeconds: params.durationSeconds,
        isBillable: params.isBillable,
      ),
    );
  }

  @override
  Future<Either<Failure, TimeEntry>> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  }) async {
    calls.add('patch $authUserId ${params.entryId}');
    patched.add(params);
    if (failure case final failure?) return Left(failure);
    return Right(
      TimeEntry(
        id: params.entryId,
        authUserId: authUserId,
        workDate: params.workDate ?? '2026-12-16',
        durationSeconds: params.durationSeconds ?? 0,
        isBillable: true,
      ),
    );
  }

  DateTime? unlockedUntil;

  @override
  Future<Either<Failure, DateTime?>> grantEditUnlock({
    required int authUserId,
    required String workDate,
  }) async {
    calls.add('unlock $authUserId $workDate');
    if (failure case final failure?) return Left(failure);
    return Right(unlockedUntil);
  }

  @override
  Future<Either<Failure, void>> deleteEntry({
    required int authUserId,
    required String entryId,
  }) async {
    calls.add('delete $authUserId $entryId');
    return failDelete
        ? const Left(ServerFailure('нет связи'))
        : const Right(null);
  }
}

class FakeTeams extends Fake implements TtSettingsRepository {
  List<TtTeam> teams = const [
    TtTeam(
      id: 'team',
      name: 'Судебная практика',
      partnerAuthUserId: 1,
      memberAuthUserIds: [2],
      isArchived: false,
    ),
  ];

  @override
  Future<List<TtTeam>> listTeams({bool includeArchived = false}) async => teams;
}

class FakeOverview extends Fake implements TtOverviewRepository {
  List<TtUser> users = const [];

  @override
  Future<List<TtUser>> listUsers() async => users;
}

class FakeExpensesRepository extends Fake implements ExpensesRepository {}

class MemoryReportPrefs implements TtReportPrefs {
  TtReportFilters? saved;

  @override
  TtReportFilters? read(DateTime today) => saved;

  @override
  Future<void> write(TtReportFilters filters) async => saved = filters;
}

const reportsOffline = ServerException('Нет связи с сервером');
