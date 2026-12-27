import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/expense.dart';
import '../../domain/expense_report.dart';
import '../../domain/repositories/expense_report_repository.dart';

enum ExpenseReportExport { full, table }

class ExpenseReportState extends Equatable {
  ExpenseReportState({
    required this.scope,
    required this.anchor,
    required this.range,
    required this.columns,
    this.period = ExpenseReportPeriod.ytd,
    this.loading = true,
    this.error,
    this.rows = const [],
    this.filters = const ExpenseReportFilters(),
    this.exporting,
    this.exportError,
  });

  final ExpenseReportScope scope;
  final ExpenseReportPeriod? period;
  final DateTime anchor;
  final ExpenseReportRange range;
  final bool loading;
  final String? error;
  final List<Expense> rows;
  final ExpenseReportFilters filters;
  final Set<ExpenseReportColumn> columns;
  final ExpenseReportExport? exporting;
  final String? exportError;

  late final List<Expense> visible = rows.where(filters.matches).toList();
  late final ExpenseReportSummary summary = ExpenseReportSummary.of(
    visible,
    scope,
  );

  bool get canShift => period != null && period != ExpenseReportPeriod.all;

  ExpenseReportState copyWith({
    ExpenseReportScope? scope,
    ExpenseReportPeriod? Function()? period,
    DateTime? anchor,
    ExpenseReportRange? range,
    bool? loading,
    String? Function()? error,
    List<Expense>? rows,
    ExpenseReportFilters? filters,
    Set<ExpenseReportColumn>? columns,
    ExpenseReportExport? Function()? exporting,
    String? Function()? exportError,
  }) => ExpenseReportState(
    scope: scope ?? this.scope,
    period: period == null ? this.period : period(),
    anchor: anchor ?? this.anchor,
    range: range ?? this.range,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    rows: rows ?? this.rows,
    filters: filters ?? this.filters,
    columns: columns ?? this.columns,
    exporting: exporting == null ? this.exporting : exporting(),
    exportError: exportError == null ? this.exportError : exportError(),
  );

  @override
  List<Object?> get props => [
    scope,
    period,
    anchor,
    range,
    loading,
    error,
    rows,
    filters,
    columns,
    exporting,
    exportError,
  ];
}

class ExpenseReportCubit extends Cubit<ExpenseReportState> {
  ExpenseReportCubit({
    required ExpenseReportRepository repository,
    ExpenseReportScope scope = ExpenseReportScope.company,
    DateTime Function()? clock,
  }) : this._(repository, scope, clock ?? DateTime.now);

  ExpenseReportCubit._(this._repository, ExpenseReportScope scope, this._clock)
    : super(
        ExpenseReportState(
          scope: scope,
          anchor: _clock(),
          range: ExpenseReportPeriod.ytd.range(_clock()),
          columns: _repository.columns(scope),
        ),
      );

  final ExpenseReportRepository _repository;
  final DateTime Function() _clock;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    emit(state.copyWith(loading: true, error: () => null));
    final result = await _repository.loadAll([
      expenseReportQuery(state.scope, state.range),
    ]);
    if (isClosed || request != _request) return;
    emit(
      result.fold(
        (failure) => state.copyWith(
          loading: false,
          error: () => failure.message,
          rows: const [],
        ),
        (rows) => state.copyWith(loading: false, rows: rows),
      ),
    );
  }

  Future<void> setScope(ExpenseReportScope scope) async {
    if (scope == state.scope) return;
    emit(
      state.copyWith(
        scope: scope,
        rows: const [],
        filters: state.filters.copyWith(types: const {}),
        columns: _repository.columns(scope),
        exportError: () => null,
      ),
    );
    await load();
  }

  Future<void> _setPeriod(ExpenseReportPeriod period, DateTime anchor) {
    emit(
      state.copyWith(
        period: () => period,
        anchor: anchor,
        range: period.range(anchor),
      ),
    );
    return load();
  }

  Future<void> setPeriod(ExpenseReportPeriod period) =>
      _setPeriod(period, _clock());

  Future<void> shift(int direction) async {
    final period = state.period;
    if (period == null || !state.canShift) return;
    await _setPeriod(period, period.shift(state.anchor, direction));
  }

  Future<void> setDates(DateTime from, DateTime to) {
    emit(
      state.copyWith(
        period: () => null,
        range: ExpenseReportRange(from: from, to: to),
      ),
    );
    return load();
  }

  void setFilters(ExpenseReportFilters filters) =>
      emit(state.copyWith(filters: filters));

  Future<void> toggleColumn(ExpenseReportColumn column) async {
    final columns = {...state.columns};
    if (!columns.remove(column)) columns.add(column);
    if (columns.isEmpty) return;
    await _setColumns(columns);
  }

  Future<void> resetColumns() =>
      _setColumns(ExpenseReportColumn.defaults(state.scope));

  Future<void> _setColumns(Set<ExpenseReportColumn> columns) async {
    emit(state.copyWith(columns: columns));
    await _repository.saveColumns(state.scope, columns);
  }

  Future<ExpenseReportFile?> export(
    ExpenseReportExport kind, {
    required String title,
  }) async {
    if (state.exporting != null || state.loading || state.visible.isEmpty) {
      return null;
    }
    emit(state.copyWith(exporting: () => kind, exportError: () => null));
    final document = ExpenseReportDocument(
      title: title.trim().isEmpty ? state.scope.title : title.trim(),
      range: state.range,
      rows: state.visible,
      loaded: state.rows.length,
      columns: state.columns,
    );
    final result = switch (kind) {
      ExpenseReportExport.full => await _repository.fullReport(document),
      ExpenseReportExport.table => await _repository.tableReport(document),
    };
    if (isClosed) return null;
    return result.fold(
      (failure) {
        emit(
          state.copyWith(
            exporting: () => null,
            exportError: () => failure.message,
          ),
        );
        return null;
      },
      (file) {
        emit(state.copyWith(exporting: () => null));
        return file;
      },
    );
  }
}
