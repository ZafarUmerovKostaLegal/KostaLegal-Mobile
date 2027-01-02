import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_entry.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../../domain/tt_report_logic.dart';

const _pageSize = 500;
const _maxPages = 20;

class TtPreviewProject extends Equatable {
  const TtPreviewProject({
    required this.id,
    required this.name,
    this.client = '',
  });

  final String id;
  final String name;
  final String client;

  @override
  List<Object?> get props => [id, name, client];
}

class TtReportPreviewState extends Equatable {
  const TtReportPreviewState({
    required this.filters,
    this.project,
    this.clientId = '',
    this.clientName = '',
    this.teamId = '',
    this.rows = const [],
    this.entries = const [],
    this.totals,
    this.duplicates = const {},
    this.truncated = false,
    this.loading = true,
    this.error,
    this.search = '',
    this.detailed = false,
    this.users = const [],
    this.teams = const [],
    this.scopes = const {},
    this.review,
    this.reviewLoaded = false,
    this.busy = false,
    this.message,
    this.messageId = 0,
    this.changes = 0,
  });

  final TtReportFilters filters;
  final TtPreviewProject? project;
  final String clientId;
  final String clientName;
  final String teamId;
  final List<TtReportRow> rows;
  final List<TtReportEntry> entries;
  final TtReportTotals? totals;
  final Set<String> duplicates;
  final bool truncated;
  final bool loading;
  final String? error;
  final String search;
  final bool detailed;
  final List<TtReportFilterUser> users;
  final List<TtTeam> teams;
  final Map<String, String> scopes;
  final TtPartnerConfirmation? review;
  final bool reviewLoaded;
  final bool busy;
  final String? message;
  final int messageId;
  final int changes;

  bool get showsEntries =>
      filters.type == TtReportType.time &&
      filters.groupBy != TtReportGroupBy.team;

  int get filterCount =>
      (filters.userIds.isEmpty ? 0 : 1) +
      (teamId.isEmpty ? 0 : 1) +
      (project == null ? 0 : 1);

  List<TtReportEntry> get visibleEntries {
    final q = search.trim().toLowerCase();
    return q.isEmpty
        ? entries
        : [
            for (final e in entries)
              if (e.searchHaystack.contains(q)) e,
          ];
  }

  List<TtReportRow> get visibleRows {
    final q = search.trim().toLowerCase();
    return q.isEmpty
        ? rows
        : [
            for (final r in rows)
              if (r.searchHaystack.contains(q)) r,
          ];
  }

  List<TtPreviewProject> get entryProjects {
    final found = <String, TtPreviewProject>{};
    for (final e in entries) {
      if (e.projectId.isEmpty) continue;
      found[e.projectId] ??= TtPreviewProject(
        id: e.projectId,
        name: e.projectName.isEmpty ? 'Проект' : e.projectName,
        client: e.clientName,
      );
    }
    return found.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  TtReportPreviewState copyWith({
    TtReportFilters? filters,
    TtPreviewProject? Function()? project,
    String? clientId,
    String? clientName,
    String? teamId,
    List<TtReportRow>? rows,
    List<TtReportEntry>? entries,
    TtReportTotals? Function()? totals,
    Set<String>? duplicates,
    bool? truncated,
    bool? loading,
    String? Function()? error,
    String? search,
    bool? detailed,
    List<TtReportFilterUser>? users,
    List<TtTeam>? teams,
    Map<String, String>? scopes,
    TtPartnerConfirmation? Function()? review,
    bool? reviewLoaded,
    bool? busy,
    String? message,
    bool changed = false,
  }) => TtReportPreviewState(
    filters: filters ?? this.filters,
    project: project == null ? this.project : project(),
    clientId: clientId ?? this.clientId,
    clientName: clientName ?? this.clientName,
    teamId: teamId ?? this.teamId,
    rows: rows ?? this.rows,
    entries: entries ?? this.entries,
    totals: totals == null ? this.totals : totals(),
    duplicates: duplicates ?? this.duplicates,
    truncated: truncated ?? this.truncated,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    search: search ?? this.search,
    detailed: detailed ?? this.detailed,
    users: users ?? this.users,
    teams: teams ?? this.teams,
    scopes: scopes ?? this.scopes,
    review: review == null ? this.review : review(),
    reviewLoaded: reviewLoaded ?? this.reviewLoaded,
    busy: busy ?? this.busy,
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
    changes: changed ? changes + 1 : changes,
  );

  @override
  List<Object?> get props => [
    filters,
    project,
    clientId,
    clientName,
    teamId,
    rows,
    entries,
    totals,
    duplicates,
    truncated,
    loading,
    error,
    search,
    detailed,
    users,
    teams,
    scopes,
    review,
    reviewLoaded,
    busy,
    messageId,
    changes,
  ];
}

class TtReportPreviewCubit extends Cubit<TtReportPreviewState> {
  TtReportPreviewCubit({
    required TtReportsRepository reports,
    required TimeTrackingRepository tracking,
    required TtSettingsRepository settings,
    required this.args,
    required this.today,
    this.user,
  }) : _reports = reports,
       _tracking = tracking,
       _settings = settings,
       super(
         TtReportPreviewState(
           filters: args.filters.section.isPartnerScoped
               ? args.filters
               : args.filters.copyWith(section: TtReportSection.build),
           project: args.projectId.isEmpty
               ? null
               : TtPreviewProject(
                   id: args.projectId,
                   name: args.projectName,
                   client: args.clientName,
                 ),
           clientId: args.clientId,
           clientName: args.clientId.isEmpty ? '' : args.clientName,
           review: args.confirmation,
         ),
       );

  final TtReportsRepository _reports;
  final TimeTrackingRepository _tracking;
  final TtSettingsRepository _settings;
  final TtReportPreviewArgs args;
  final DateTime today;
  final User? user;
  int _request = 0;
  int _reviewRequest = 0;

  TtReportQuery get query {
    final filters = state.filters;
    final project = state.project?.id;
    return TtReportQuery(
      type: filters.type,
      dateFrom: filters.range.dateFrom,
      dateTo: filters.range.dateTo,
      groupBy: filters.type == TtReportType.time && project != null
          ? TtReportGroupBy.projects
          : filters.groupBy,
      userIds: ttEffectiveUserIds(
        filters.userIds,
        ttTeamMemberIds(state.teams, state.teamId),
      ),
      projectIds: project == null ? args.projectIds : [project],
      clientId: state.clientId,
      includeFixedFee:
          filters.type != TtReportType.time || filters.includeFixedFee,
      partnerConfirmedOnly: filters.confirmedOnly,
      perPage: _pageSize,
    );
  }

  Future<void> start() async {
    await Future.wait([load(), _loadLists(), loadReview(), _loadScopes()]);
  }

  Future<void> load({bool quiet = false}) async {
    final request = ++_request;
    emit(state.copyWith(loading: !quiet, error: () => null));
    try {
      final base = query;
      final rows = <TtReportRow>[];
      TtReportTotals? totals;
      for (var page = 1; page <= _maxPages; page++) {
        final res = await _reports.fetchReport(base.withPage(page));
        if (isClosed || request != _request) return;
        rows.addAll(res.rows);
        totals ??= res.totals;
        if (!res.hasMore) break;
      }
      final entries = state.showsEntries
          ? ttSortEntries(ttFlattenEntries(rows))
          : const <TtReportEntry>[];
      emit(
        state.copyWith(
          rows: rows,
          entries: entries,
          totals: () => totals,
          duplicates: ttDuplicateKeys(entries),
          truncated: state.showsEntries && ttHasTruncatedEntries(rows),
          loading: false,
        ),
      );
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(
        quiet
            ? state.copyWith(loading: false, message: userErrorText(e))
            : state.copyWith(loading: false, error: () => userErrorText(e)),
      );
    }
  }

  Future<void> _loadLists() async {
    try {
      final users = await _reports.listFilterUsers();
      if (!isClosed) emit(state.copyWith(users: users));
    } catch (_) {}
    try {
      final teams = await _settings.listTeams();
      if (!isClosed) {
        emit(state.copyWith(teams: teams.where((t) => !t.isArchived).toList()));
      }
    } catch (_) {}
  }

  Future<void> _loadScopes() async {
    final project = state.project?.id;
    if (project == null) {
      if (state.scopes.isNotEmpty) emit(state.copyWith(scopes: const {}));
      return;
    }
    try {
      final scopes = await _reports.listScopeNames(project);
      if (isClosed || state.project?.id != project) return;
      emit(state.copyWith(scopes: scopes));
    } catch (_) {}
  }

  Future<void> loadReview() async {
    final request = ++_reviewRequest;
    final project = state.project?.id;
    if (project == null) {
      emit(state.copyWith(review: () => null, reviewLoaded: true));
      return;
    }
    if (args.readOnly) {
      emit(state.copyWith(reviewLoaded: true));
      return;
    }
    emit(state.copyWith(reviewLoaded: false));
    try {
      final (pending, confirmed) = await (
        _reports.listPendingConfirmations(
          allScope: canViewAllReviewReports(user),
          pageSize: 200,
        ),
        _reports.listConfirmedConfirmations(),
      ).wait;
      if (isClosed || request != _reviewRequest) return;
      final range = state.filters.range;
      emit(
        state.copyWith(
          review: () => ttFindReview(
            projectId: project,
            from: range.dateFrom,
            to: range.dateTo,
            items: [...pending.items, ...confirmed],
          ),
          reviewLoaded: true,
        ),
      );
    } catch (e) {
      if (isClosed || request != _reviewRequest) return;
      emit(
        state.copyWith(
          message: 'Не удалось проверить согласование: ${userErrorText(e)}',
        ),
      );
    }
  }

  Future<void> apply(TtReportFilters filters) async {
    if (filters == state.filters) return;
    final periodChanged = filters.range != state.filters.range;
    emit(state.copyWith(filters: filters));
    await Future.wait([load(), if (periodChanged) loadReview()]);
  }

  Future<void> selectProject(TtPreviewProject? project) async {
    if (project == state.project) return;
    emit(state.copyWith(project: () => project));
    await Future.wait([load(), loadReview(), _loadScopes()]);
  }

  Future<void> clearClient() async {
    emit(state.copyWith(clientId: '', clientName: ''));
    await load();
  }

  Future<void> applyScope({
    required List<int> userIds,
    required String teamId,
    required TtPreviewProject? project,
  }) async {
    final next = state.copyWith(
      teamId: teamId,
      project: () => project,
      filters: state.filters.copyWith(userIds: userIds),
    );
    if (next == state) return;
    final projectChanged = project != state.project;
    emit(next);
    await Future.wait([
      load(),
      if (projectChanged) ...[loadReview(), _loadScopes()],
    ]);
  }

  void search(String text) => emit(state.copyWith(search: text));

  void toggleDetailed() => emit(state.copyWith(detailed: !state.detailed));

  Future<List<TtPreviewProject>> projectOptions() async {
    final base = query;
    final res = await _reports.fetchReport(
      TtReportQuery(
        type: TtReportType.time,
        groupBy: TtReportGroupBy.projects,
        dateFrom: base.dateFrom,
        dateTo: base.dateTo,
        clientId: base.clientId,
        projectIds: args.projectIds,
        perPage: _pageSize,
      ),
    );
    final found = <String, TtPreviewProject>{
      for (final row in res.rows)
        if (row.projectId.isNotEmpty)
          row.projectId: TtPreviewProject(
            id: row.projectId,
            name: row.title,
            client: row.subtitle,
          ),
    };
    return found.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<TtReportFile?> export(TtExportFormat format) async {
    if (state.busy) return null;
    emit(state.copyWith(busy: true));
    try {
      final file = await _reports.exportReport(query, format);
      if (!isClosed) emit(state.copyWith(busy: false));
      return file;
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(busy: false, message: userErrorText(e)));
      }
      return null;
    }
  }

  Future<bool> submit(TtPreviewProject project) => _review(() async {
    final range = state.filters.range;
    await _reports.submitPreview(
      projectId: project.id,
      dateFrom: range.dateFrom,
      dateTo: range.dateTo,
    );
    return 'Отчёт отправлен партнёрам на согласование';
  });

  Future<bool> sign() async {
    final id = state.review?.id;
    if (id == null) return false;
    return _review(() async {
      final result = await _reports.confirm(id);
      return result.isFullyConfirmed
          ? 'Отчёт полностью подтверждён всеми партнёрами'
          : 'Отчёт подписан';
    });
  }

  Future<bool> _review(Future<String> Function() action) async {
    if (state.busy) return false;
    emit(state.copyWith(busy: true));
    try {
      final message = await action();
      if (isClosed) return true;
      emit(state.copyWith(busy: false, message: message, changed: true));
      await loadReview();
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(busy: false, message: userErrorText(e)));
        await loadReview();
      }
      return false;
    }
  }

  Future<bool> saveEntry(TtReportEntry entry, PatchTimeEntryParams params) =>
      _edit(
        () async => _ok(
          await _tracking.patchEntry(
            authUserId: entry.authUserId,
            params: params,
          ),
        ),
        'Запись сохранена',
      );

  Future<bool> addEntry(int userId, CreateTimeEntryParams params) => _edit(
    () async =>
        _ok(await _tracking.createEntry(authUserId: userId, params: params)),
    'Запись добавлена',
  );

  Future<bool> duplicateEntry(TtReportEntry entry, String workDate) => _edit(
    () async => _ok(
      await _tracking.createEntry(
        authUserId: entry.authUserId,
        params: _copyOf(entry, workDate),
      ),
    ),
    'Запись продублирована',
  );

  Future<bool> reassignEntry(TtReportEntry entry, int userId) =>
      _edit(() async {
        final created = _ok(
          await _tracking.createEntry(
            authUserId: userId,
            params: _copyOf(entry, entry.workDate),
          ),
        );
        try {
          await _reports.releaseEntry(
            authUserId: entry.authUserId,
            entryId: entry.id,
          );
        } catch (_) {
          final undone = await _tracking.deleteEntry(
            authUserId: userId,
            entryId: created.id,
          );
          if (undone.isLeft()) {
            throw const ServerException(
              'Копия создана, но исходная запись осталась. '
              'Удалите лишнюю запись вручную',
            );
          }
          rethrow;
        }
      }, 'Запись передана другому сотруднику');

  Future<bool> deleteEntry(TtReportEntry entry) => _edit(
    () async => _ok(
      await _tracking.deleteEntry(
        authUserId: entry.authUserId,
        entryId: entry.id,
      ),
    ),
    'Запись удалена',
  );

  Future<bool> colorEntry(TtReportEntry entry, String? color) => _edit(
    () => _reports.setEntryColor(
      authUserId: entry.authUserId,
      entryId: entry.id,
      color: color,
    ),
    color == null ? 'Цвет снят' : 'Цвет изменён',
  );

  Future<bool> nameScope(String color, String name) async {
    final project = state.project?.id;
    if (project == null) return false;
    try {
      await _reports.saveScopeName(project, color, name);
      if (isClosed) return true;
      emit(state.copyWith(scopes: {...state.scopes, color: name}));
      return true;
    } catch (e) {
      if (!isClosed) emit(state.copyWith(message: userErrorText(e)));
      return false;
    }
  }

  static CreateTimeEntryParams _copyOf(TtReportEntry entry, String workDate) {
    final source = ttEntryToTimeEntry(entry);
    return CreateTimeEntryParams(
      workDate: workDate,
      durationSeconds: source.durationSeconds,
      isBillable: source.isBillable,
      projectId: source.projectId,
      taskId: source.taskId,
      description: source.description,
    );
  }

  static T _ok<T>(Either<Failure, T> result) => result.fold(
    (failure) => throw ServerException(failure.message),
    (value) => value,
  );

  Future<bool> _edit(Future<void> Function() action, String done) async {
    if (state.busy || args.readOnly) return false;
    emit(state.copyWith(busy: true));
    try {
      await action();
      if (isClosed) return true;
      emit(state.copyWith(busy: false, message: done, changed: true));
      await Future.wait([load(quiet: true), loadReview()]);
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(state.copyWith(busy: false, message: userErrorText(e)));
      }
      return false;
    }
  }
}
