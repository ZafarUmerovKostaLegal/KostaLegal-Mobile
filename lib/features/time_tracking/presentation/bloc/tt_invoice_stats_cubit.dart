import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../accounting/domain/accounting_repository.dart';
import '../../../accounting/domain/invoice_registry.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/repositories/tt_invoices_repository.dart';
import '../../domain/tt_invoice_logic.dart';

enum TtStatsSource {
  registry('Реестр', 'Ручной реестр за 2026 год'),
  system('Система', 'Счета, выставленные в системе за 2026 год');

  const TtStatsSource(this.label, this.hint);

  final String label;
  final String hint;
}

class TtInvoiceStatsState extends Equatable {
  const TtInvoiceStatsState({
    this.source = TtStatsSource.registry,
    this.loading = true,
    this.error,
    this.stats = const [],
    this.currency = '',
  });

  final TtStatsSource source;
  final bool loading;
  final String? error;
  final List<TtCurrencyStats> stats;
  final String currency;

  TtCurrencyStats? get selected {
    for (final s in stats) {
      if (s.currency == currency) return s;
    }
    return stats.isEmpty ? null : stats.first;
  }

  @override
  List<Object?> get props => [source, loading, error, stats, currency];
}

class TtInvoiceStatsCubit extends Cubit<TtInvoiceStatsState> {
  TtInvoiceStatsCubit({required this.invoices, required this.registry})
    : super(const TtInvoiceStatsState());

  final TtInvoicesRepository invoices;
  final AccountingRepository registry;
  int _token = 0;

  Future<void> load({TtStatsSource? source}) async {
    final next = source ?? state.source;
    final token = ++_token;
    if (next != state.source || state.stats.isEmpty) {
      emit(TtInvoiceStatsState(source: next, currency: state.currency));
    }
    try {
      final stats = switch (next) {
        TtStatsSource.registry => await invoices.registryStatistics(),
        TtStatsSource.system => ttStatsFromRows([
          for (final row in (await registry.registrySheet(
            registrySystemYear,
          )).rows)
            if (isRegistryRevenue(row)) ..._shares(row),
        ]),
      };
      if (isClosed || token != _token) return;
      emit(
        TtInvoiceStatsState(
          source: next,
          loading: false,
          stats: stats,
          currency: state.currency,
        ),
      );
    } catch (e) {
      if (isClosed || token != _token) return;
      emit(
        TtInvoiceStatsState(
          source: next,
          loading: false,
          error: userErrorText(e),
          currency: state.currency,
        ),
      );
    }
  }

  static Iterable<({String currency, String partner, double amount})> _shares(
    RegistryRow row,
  ) sync* {
    final currency = registryCurrencyCode(row['currency'] ?? '');
    final amount = parseRegistryAmount(row['amount'] ?? '') ?? 0;
    final shares = registryPartnerShares(row);
    if (shares.isEmpty) {
      yield (currency: currency, partner: '', amount: amount);
    }
    for (final (:partner, :share) in shares) {
      yield (currency: currency, partner: partner, amount: amount * share);
    }
  }

  void selectCurrency(String currency) => emit(
    TtInvoiceStatsState(
      source: state.source,
      loading: state.loading,
      error: state.error,
      stats: state.stats,
      currency: currency,
    ),
  );
}
