import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/repositories/tt_report_prefs.dart';
import '../../domain/tt_access.dart';
import '../../domain/tt_report_logic.dart';

const _searchPages = 6;
const _searchPageSize = 500;
const _serverProjectLimit = 150;

class TtReportBuilderState extends Equatable {
  const TtReportBuilderState({
    required this.filters,
    this.rows = const [],
    this.totals,
    this.page = 1,
    this.totalEntries = 0,
    this.hasMore = false,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.users = const [],
    this.myProjectIds,
    this.confirmed = const [],
    this.pending = const [],
    this.search = '',
    this.searching = false,
    this.foundRows,
    this.submitting = const {},
    this.exporting = false,
    this.message,
    this.messageId = 0,
  });

  final TtReportFilters filters;
  final List<TtReportRow> rows;
  final TtReportTotals? totals;
  final int page;
  final int totalEntries;
  final bool hasMore;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final List<TtReportFilterUser> users;
  final List<String>? myProjectIds;
  final List<TtPartnerConfirmation> confirmed;
  final List<TtPartnerConfirmation> pending;
  final String search;
  final bool searching;
  final List<TtReportRow>? foundRows;
  final Set<String> submitting;
  final bool exporting;
  final String? message;
  final int messageId;

  bool get isSearch => search.trim().length >= 2;

  List<TtReportRow> get visibleRows {
    if (!isSearch) return rows;
    final q = search.trim().toLowerCase();
    return [
      for (final row in foundRows ?? rows)
        if (row.searchHaystack.contains(q)) row,
    ];
  }

  TtReportTotals? get visibleTotals =>
      isSearch || (filters.onlyMyProjects && rowsAreFiltered) ? null : totals;

  bool get rowsAreFiltered => (myProjectIds?.length ?? 0) > _serverProjectLimit;

  bool get noMyProjects =>
      filters.onlyMyProjects && (myProjectIds?.isEmpty ?? false);

  Map<int, TtReportFilterUser> get usersById => {
    for (final u in users) u.id: u,
  };

  TtPartnerConfirmation? reviewOf(String projectId) {
    final range = filters.range;
    return ttFindReview(
          projectId: projectId,
          from: range.dateFrom,
          to: range.dateTo,
          items: pending,
        ) ??
        ttFindReview(
          projectId: projectId,
          from: range.dateFrom,
          to: range.dateTo,
          items: confirmed,
        );
  }

  TtRowBadge badgeOf(String projectId) {
    final range = filters.range;
    return ttProjectBadge(
      projectId: projectId,
      from: range.dateFrom,
      to: range.dateTo,
      confirmed: confirmed,
    );
  }

  TtReportBuilderState copyWith({
    TtReportFilters? filters,
    List<TtReportRow>? rows,
    TtReportTotals? Function()? totals,
    int? page,
    int? totalEntries,
    bool? hasMore,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
    List<TtReportFilterUser>? users,
    List<String>? myProjectIds,
    List<TtPartnerConfirmation>? confirmed,
    List<TtPartnerConfirmation>? pending,
    String? search,
    bool? searching,
    List<TtReportRow>? Function()? foundRows,
    Set<String>? submitting,
    bool? exporting,
    String? message,
  }) => TtReportBuilderState(
    filters: filters ?? this.filters,
    rows: rows ?? this.rows,
    totals: totals == null ? this.totals : totals(),
    page: page ?? this.page,
    totalEntries: totalEntries ?? this.totalEntries,
    hasMore: hasMore ?? this.hasMore,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
    users: users ?? this.users,
    myProjectIds: myProjectIds ?? this.myProjectIds,
    confirmed: confirmed ?? this.confirmed,
    pending: pending ?? this.pending,
    search: search ?? this.search,
    searching: searching ?? this.searching,
    foundRows: foundRows == null ? this.foundRows : foundRows(),
    submitting: submitting ?? this.submitting,
    exporting: exporting ?? this.exporting,
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
  );

  @override
  List<Object?> get props => [
    filters,
    rows,
    totals,
    page,
    totalEntries,
    hasMore,
    loading,
    loadingMore,
    error,
    users,
    myProjectIds,
    confirmed,
    pending,
    search,
    searching,
    foundRows,
    submitting,
    exporting,
    messageId,
  ];
}

class TtReportBuilderCubit extends Cubit<TtReportBuilderState> {
  TtReportBuilderCubit({
    required TtReportsRepository reports,
    required TimeTrackingRepository tracking,
    required this.today,
    TtReportPrefs? prefs,
    this.user,
    this.searchDelay = const Duration(milliseconds: 350),
  }) : _reports = reports,
       _tracking = tracking,
       _prefs = prefs,
       super(
         TtReportBuilderState(
           filters: prefs?.read(today) ?? TtReportFilters(anchor: today),
         ),
       );

  final TtReportsRepository _reports;
  final TimeTrackingRepository _tracking;
  final TtReportPrefs? _prefs;
  final DateTime today;
  final User? user;
  final Duration searchDelay;
  Set<String> _myClientIds = const {};
  int _request = 0;
  int _searchRequest = 0;
  Timer? _searchTimer;

  bool get canSubmit => hasFullTimeTrackingTabs(user);

  Future<void> start() async {
    await Future.wait([_loadUsers(), load(), loadReviews()]);
  }

  Future<void> _loadUsers() async {
    try {
      final users = await _reports.listFilterUsers();
      if (isClosed) return;
      final only = users.length == 1 && users.first.id == user?.id;
      emit(state.copyWith(users: users));
      if (only && state.filters.userIds.isEmpty) {
        await apply(state.filters.copyWith(userIds: [users.first.id]));
      }
    } catch (_) {}
  }

  Future<void> loadReviews() async {
    try {
      final all = canViewAllReviewReports(user);
      final confirmed = _reports.listConfirmedConfirmations();
      final pending = _reports.listPendingConfirmations(
        allScope: all,
        pageSize: 200,
      );
      final (done, waiting) = await (confirmed, pending).wait;
      if (isClosed) return;
      emit(state.copyWith(confirmed: done, pending: waiting.items));
    } catch (_) {}
  }

  Future<void> apply(TtReportFilters filters) async {
    if (filters == state.filters) return;
    final reload =
        filters.query() != state.filters.query() ||
        filters.onlyMyProjects != state.filters.onlyMyProjects;
    emit(state.copyWith(filters: filters));
    unawaited(_prefs?.write(filters));
    if (reload && filters.section.isBuilder) await load();
  }

  Future<List<String>> _myProjects() async {
    final known = state.myProjectIds;
    if (known != null) return known;
    final id = user?.id;
    if (id == null) return const [];
    final result = await _tracking.loadTimesheetProjects(authUserId: id);
    return result.fold((failure) => throw ServerException(failure.message), (
      projects,
    ) {
      _myClientIds = {for (final p in projects) p.clientId};
      return [for (final p in projects) p.id];
    });
  }

  Future<TtReportPage> _fetch(int page, {int perPage = 100}) async {
    final filters = state.filters;
    if (!filters.onlyMyProjects) {
      return _reports.fetchReport(
        filters.query().withPage(page, perPage: perPage),
      );
    }
    final mine = await _myProjects();
    if (!isClosed && state.myProjectIds == null) {
      emit(state.copyWith(myProjectIds: mine));
    }
    if (mine.isEmpty) {
      return const TtReportPage(
        rows: [],
        page: 1,
        totalPages: 1,
        totalEntries: 0,
      );
    }
    if (mine.length <= _serverProjectLimit) {
      return _reports.fetchReport(
        filters.query(projectIds: mine).withPage(page, perPage: perPage),
      );
    }
    final allowed = mine.toSet();
    final res = await _reports.fetchReport(
      filters.query().withPage(page, perPage: _searchPageSize),
    );
    return TtReportPage(
      rows: [
        for (final row in res.rows)
          if (row.projectId.isNotEmpty
              ? allowed.contains(row.projectId)
              : row.clientId.isEmpty || _myClientIds.contains(row.clientId))
            row,
      ],
      page: res.page,
      totalPages: res.totalPages,
      totalEntries: res.totalEntries,
      nextPage: res.nextPage,
      totals: res.totals,
    );
  }

  Future<void> load() async {
    final request = ++_request;
    _searchRequest++;
    emit(
      state.copyWith(
        loading: true,
        error: () => null,
        foundRows: () => null,
        searching: false,
      ),
    );
    try {
      final res = await _fetch(1);
      if (isClosed || request != _request) return;
      emit(
        state.copyWith(
          rows: res.rows,
          totals: () => res.totals,
          page: res.page,
          totalEntries: res.totalEntries,
          hasMore: res.hasMore,
          loading: false,
          loadingMore: false,
        ),
      );
      if (state.isSearch) unawaited(_searchAll());
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> refresh() => Future.wait([load(), loadReviews()]);

  Future<void> loadMore() async {
    if (state.loadingMore || !state.hasMore) return;
    final request = _request;
    emit(state.copyWith(loadingMore: true));
    try {
      final res = await _fetch(state.page + 1);
      if (isClosed || request != _request) return;
      emit(
        state.copyWith(
          rows: [...state.rows, ...res.rows],
          page: res.page,
          hasMore: res.hasMore,
          loadingMore: false,
        ),
      );
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(loadingMore: false, message: userErrorText(e)));
    }
  }

  void search(String text) {
    _searchTimer?.cancel();
    emit(state.copyWith(search: text));
    if (!state.isSearch || !state.hasMore || state.foundRows != null) return;
    _searchTimer = Timer(searchDelay, () => unawaited(_searchAll()));
  }

  Future<void> _searchAll() async {
    if (!state.hasMore || state.foundRows != null) return;
    final request = ++_searchRequest;
    emit(state.copyWith(searching: true));
    try {
      final rows = <TtReportRow>[];
      for (var page = 1; page <= _searchPages; page++) {
        final res = await _fetch(page, perPage: _searchPageSize);
        if (isClosed || request != _searchRequest) return;
        rows.addAll(res.rows);
        if (!res.hasMore) break;
      }
      emit(state.copyWith(foundRows: () => rows, searching: false));
    } catch (e) {
      if (isClosed || request != _searchRequest) return;
      emit(state.copyWith(searching: false, message: userErrorText(e)));
    }
  }

  Future<bool> submit(TtReportRow row) async {
    final id = row.projectId;
    if (id.isEmpty || state.submitting.contains(id)) return false;
    final range = state.filters.range;
    emit(state.copyWith(submitting: {...state.submitting, id}));
    try {
      await _reports.submitPreview(
        projectId: id,
        dateFrom: range.dateFrom,
        dateTo: range.dateTo,
      );
      if (isClosed) return true;
      emit(
        state.copyWith(
          submitting: {...state.submitting}..remove(id),
          message: 'Отчёт отправлен партнёрам на согласование',
        ),
      );
      await loadReviews();
      return true;
    } catch (e) {
      if (isClosed) return false;
      emit(
        state.copyWith(
          submitting: {...state.submitting}..remove(id),
          message: userErrorText(e),
        ),
      );
      return false;
    }
  }

  Future<TtReportFile?> export(TtExportFormat format) async {
    if (state.exporting) return null;
    emit(state.copyWith(exporting: true));
    try {
      final mine = state.filters.onlyMyProjects
          ? await _myProjects()
          : const <String>[];
      if (mine.length > _serverProjectLimit) {
        throw const ServerException(
          'Слишком много проектов для выгрузки. Снимите фильтр «Мои проекты»',
        );
      }
      final file = await _reports.exportReport(
        state.filters.query(projectIds: mine),
        format,
      );
      if (!isClosed) emit(state.copyWith(exporting: false));
      return file;
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(exporting: false, message: userErrorText(e)));
      }
      return null;
    }
  }

  TtReportPreviewArgs previewArgs([TtReportRow? row]) {
    final byClient = state.filters.groupBy == TtReportGroupBy.clients;
    final mine = state.filters.onlyMyProjects
        ? state.myProjectIds ?? const <String>[]
        : const <String>[];
    if (row == null) {
      return TtReportPreviewArgs(filters: state.filters, projectIds: mine);
    }
    return TtReportPreviewArgs(
      filters: byClient
          ? state.filters.copyWith(groupBy: TtReportGroupBy.projects)
          : state.filters,
      projectIds: mine,
      projectId: byClient ? '' : row.projectId,
      projectName: byClient ? '' : row.title,
      clientId: byClient ? row.clientId : '',
      clientName: byClient ? row.title : row.subtitle,
    );
  }

  @override
  Future<void> close() {
    _searchTimer?.cancel();
    return super.close();
  }
}
