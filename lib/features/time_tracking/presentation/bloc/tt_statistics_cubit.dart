import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_statistics.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/repositories/tt_statistics_repository.dart';

class TtStatisticsState extends Equatable {
  const TtStatisticsState({
    required this.period,
    this.kind = StatsKind.project,
    this.subjects = const {},
    this.selected = const {},
    this.subjectsLoading = false,
    this.report,
    this.loading = false,
    this.loadingMore = false,
    this.error,
  });

  final TtReportFilters period;
  final StatsKind kind;
  final Map<StatsKind, List<StatsSubject>> subjects;
  final Map<StatsKind, StatsSubject> selected;
  final bool subjectsLoading;
  final StatsReport? report;
  final bool loading;
  final bool loadingMore;
  final String? error;

  StatsSubject? get subject => selected[kind];

  List<StatsSubject>? get options => subjects[kind];

  TtStatisticsState copyWith({
    TtReportFilters? period,
    StatsKind? kind,
    Map<StatsKind, List<StatsSubject>>? subjects,
    Map<StatsKind, StatsSubject>? selected,
    bool? subjectsLoading,
    StatsReport? Function()? report,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
  }) => TtStatisticsState(
    period: period ?? this.period,
    kind: kind ?? this.kind,
    subjects: subjects ?? this.subjects,
    selected: selected ?? this.selected,
    subjectsLoading: subjectsLoading ?? this.subjectsLoading,
    report: report == null ? this.report : report(),
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    period,
    kind,
    subjects,
    selected,
    subjectsLoading,
    report,
    loading,
    loadingMore,
    error,
  ];
}

class TtStatisticsCubit extends Cubit<TtStatisticsState> {
  TtStatisticsCubit({
    required TtStatisticsRepository repository,
    required TimeTrackingRepository tracking,
    required int userId,
    required DateTime today,
  }) : _repository = repository,
       _tracking = tracking,
       _userId = userId,
       super(TtStatisticsState(period: TtReportFilters(anchor: today)));

  static const maxPages = 10;

  final TtStatisticsRepository _repository;
  final TimeTrackingRepository _tracking;
  final int _userId;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    final kind = state.kind;
    final subject = state.subject;
    final needSubjects = state.options == null;
    emit(
      state.copyWith(
        subjectsLoading: needSubjects,
        loading: subject != null,
        loadingMore: false,
        error: () => null,
      ),
    );
    if (needSubjects) await _loadSubjects(kind, request);
    if (subject != null && _current(request)) {
      await _loadReport(kind, subject, request);
    }
  }

  Future<void> show(StatsKind kind) {
    if (kind == state.kind) return Future.value();
    emit(state.copyWith(kind: kind, report: () => null));
    return load();
  }

  Future<void> choose(StatsSubject subject) {
    emit(
      state.copyWith(
        selected: {...state.selected, state.kind: subject},
        report: () => null,
      ),
    );
    return load();
  }

  Future<void> setPeriod(TtReportFilters period) {
    if (period == state.period) return Future.value();
    emit(state.copyWith(period: period, report: () => null));
    return load();
  }

  bool _current(int request) => !isClosed && request == _request;

  void _fail(Object error, int request) {
    if (!_current(request)) return;
    emit(
      state.copyWith(
        subjectsLoading: false,
        loading: false,
        loadingMore: false,
        error: () => userErrorText(error),
      ),
    );
  }

  Future<void> _loadSubjects(StatsKind kind, int request) async {
    try {
      final loaded = kind == StatsKind.project
          ? {StatsKind.project: await _projects()}
          : await _people();
      if (isClosed) return;
      emit(
        state.copyWith(
          subjects: {...state.subjects, ...loaded},
          subjectsLoading: request == _request ? false : null,
        ),
      );
    } catch (e) {
      _fail(e, request);
    }
  }

  Future<List<StatsSubject>> _projects() async {
    final result = await _tracking.loadTimesheetProjects(authUserId: _userId);
    final projects = result.fold(
      (failure) => throw ServerException(failure.message),
      (projects) => projects,
    );
    return [
      for (final project in projects)
        StatsSubject(
          id: project.id,
          name: project.name,
          note: project.clientName,
        ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<Map<StatsKind, List<StatsSubject>>> _people() async {
    final (:teams, :people) = await _repository.subjects();
    return {StatsKind.team: teams, StatsKind.person: people};
  }

  Future<StatsReport> _page(StatsKind kind, StatsSubject subject, int page) {
    final range = state.period.range;
    return _repository.report(
      kind: kind,
      subjectId: subject.id,
      from: range.dateFrom,
      to: range.dateTo,
      page: page,
    );
  }

  Future<void> _loadReport(
    StatsKind kind,
    StatsSubject subject,
    int request,
  ) async {
    try {
      var report = await _page(kind, subject, 1);
      if (!_current(request)) return;
      var page = 1;
      bool more() => !report.complete && page < maxPages;
      emit(
        state.copyWith(
          report: () => report,
          loading: false,
          loadingMore: more(),
        ),
      );
      while (more()) {
        final next = await _page(kind, subject, ++page);
        if (!_current(request)) return;
        if (next.rows.isEmpty) page = maxPages;
        report = report.withMore(next.rows);
        emit(state.copyWith(report: () => report, loadingMore: more()));
      }
    } catch (e) {
      _fail(e, request);
    }
  }
}
