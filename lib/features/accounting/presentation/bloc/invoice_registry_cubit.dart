import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';

import '../../domain/accounting_repository.dart';
import '../../domain/invoice_registry.dart';

enum RegistryLoad { loading, ready, failure }

class InvoiceRegistryState {
  const InvoiceRegistryState({
    required this.year,
    this.years = const [],
    this.load = RegistryLoad.loading,
    this.rows = const [],
    this.mode = RegistrySheetMode.active,
    this.filter = const RegistryFilter(),
    this.error,
  });

  final String year;
  final List<RegistryYear> years;
  final RegistryLoad load;
  final List<RegistryRow> rows;
  final RegistrySheetMode mode;
  final RegistryFilter filter;
  final String? error;

  List<String> get yearIds {
    if (years.isEmpty) return registryYearIds;
    return [for (final y in years) y.id];
  }

  List<RegistryColumn> get columns => registryColumnsFor(year);

  List<RegistryRow> get visible => filterRegistryRows(rows, filter, [
    for (final c in columns)
      if (c.key != registryUsdColumn) c.key,
  ]);

  InvoiceRegistryState copyWith({
    String? year,
    List<RegistryYear>? years,
    RegistryLoad? load,
    List<RegistryRow>? rows,
    RegistrySheetMode? mode,
    RegistryFilter? filter,
    String? error,
  }) => InvoiceRegistryState(
    year: year ?? this.year,
    years: years ?? this.years,
    load: load ?? this.load,
    rows: rows ?? this.rows,
    mode: mode ?? this.mode,
    filter: filter ?? this.filter,
    error: error,
  );
}

class InvoiceRegistryCubit extends Cubit<InvoiceRegistryState> {
  InvoiceRegistryCubit({required AccountingRepository repository})
    : _repo = repository,
      super(
        InvoiceRegistryState(
          year: _lastYear,
          filter: _filters[_lastYear] ?? const RegistryFilter(),
        ),
      );

  static String _lastYear = '2026';
  static final Map<String, RegistryFilter> _filters = {};

  @visibleForTesting
  static void resetMemory() {
    _lastYear = '2026';
    _filters.clear();
  }

  final AccountingRepository _repo;
  int _token = 0;

  Future<void> start() async {
    _repo
        .registryYears()
        .then((years) {
          if (!isClosed && years.isNotEmpty) emit(state.copyWith(years: years));
        })
        .catchError((Object _) {});
    await _load(state.year);
  }

  Future<void> selectYear(String year) async {
    if (year == state.year && state.load == RegistryLoad.ready) return;
    _filters[state.year] = state.filter;
    _lastYear = year;
    emit(
      state.copyWith(
        year: year,
        rows: const [],
        load: RegistryLoad.loading,
        filter: _filters[year] ?? const RegistryFilter(),
      ),
    );
    await _load(year);
  }

  Future<void> refresh() => _load(state.year, silent: true);

  Future<void> _load(String year, {bool silent = false}) async {
    final token = ++_token;
    if (!silent) emit(state.copyWith(load: RegistryLoad.loading));
    try {
      final sheet = await _repo.registrySheet(year);
      if (isClosed || token != _token) return;
      emit(
        state.copyWith(
          rows: sheet.rows,
          mode: sheet.mode,
          load: RegistryLoad.ready,
        ),
      );
    } catch (e) {
      if (isClosed || token != _token) return;
      emit(state.copyWith(load: RegistryLoad.failure, error: _message(e)));
    }
  }

  void setFilter(RegistryFilter filter) {
    _filters[state.year] = filter;
    emit(state.copyWith(filter: filter));
  }

  void search(String text) => setFilter(state.filter.copyWith(search: text));

  void clearFilters() => setFilter(state.filter.cleared());

  static String _message(Object e) {
    if (e is ServerException || e is NetworkException || e is AuthException) {
      return userErrorText(e);
    }
    return 'Не удалось загрузить реестр. Проверьте подключение и повторите.';
  }
}
