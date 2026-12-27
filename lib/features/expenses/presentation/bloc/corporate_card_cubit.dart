import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/corporate_card.dart';
import '../../domain/entities/expense.dart';
import '../../domain/repositories/expense_report_repository.dart';

class CorporateCardState extends Equatable {
  CorporateCardState({
    this.loading = true,
    this.error,
    this.rows = const [],
    this.filters = const CorporateCardFilters(),
  });

  final bool loading;
  final String? error;
  final List<Expense> rows;
  final CorporateCardFilters filters;

  late final List<Expense> visible = filterCorporateCard(rows, filters);
  late final double totalUzs = expensesTotalUzs(visible);

  CorporateCardState copyWith({
    bool? loading,
    String? Function()? error,
    List<Expense>? rows,
    CorporateCardFilters? filters,
  }) => CorporateCardState(
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    rows: rows ?? this.rows,
    filters: filters ?? this.filters,
  );

  @override
  List<Object?> get props => [loading, error, rows, filters];
}

class CorporateCardCubit extends Cubit<CorporateCardState> {
  CorporateCardCubit({required ExpenseReportRepository repository})
    : _repository = repository,
      super(CorporateCardState());

  final ExpenseReportRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: () => null));
    final result = await _repository.loadAll(corporateCardQueries);
    if (isClosed) return;
    emit(
      result.fold(
        (failure) =>
            state.copyWith(loading: false, error: () => failure.message),
        (rows) => state.copyWith(loading: false, rows: rows),
      ),
    );
  }

  void setFilters(CorporateCardFilters filters) =>
      emit(state.copyWith(filters: filters));
}
