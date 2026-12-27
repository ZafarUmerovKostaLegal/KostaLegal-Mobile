import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_firm_bank.dart';
import '../../domain/repositories/tt_firm_banks_repository.dart';

class TtFirmBanksState extends Equatable {
  const TtFirmBanksState({
    this.loading = true,
    this.error,
    this.banks = const [],
    this.busy = false,
  });

  final bool loading;
  final String? error;
  final List<FirmBank> banks;
  final bool busy;

  @override
  List<Object?> get props => [loading, error, banks, busy];
}

class TtFirmBanksCubit extends Cubit<TtFirmBanksState> {
  TtFirmBanksCubit(this._repository) : super(const TtFirmBanksState());

  final TtFirmBanksRepository _repository;

  Future<void> load() async {
    emit(TtFirmBanksState(banks: state.banks, busy: state.busy));
    try {
      final banks = await _repository.list();
      if (!isClosed) emit(TtFirmBanksState(loading: false, banks: banks));
    } catch (e) {
      if (isClosed) return;
      emit(
        TtFirmBanksState(
          loading: false,
          banks: state.banks,
          error: userErrorText(e),
        ),
      );
    }
  }

  Future<String?> save(FirmBank bank) => _run(() => _repository.save(bank));

  Future<String?> setDefault(String id) =>
      _run(() => _repository.setDefault(id));

  Future<String?> delete(String id) => _run(() => _repository.delete(id));

  Future<String?> _run(Future<void> Function() action) async {
    if (state.busy) return 'Дождитесь завершения предыдущего действия';
    emit(TtFirmBanksState(loading: false, banks: state.banks, busy: true));
    String? problem;
    try {
      await action();
    } catch (e) {
      problem = userErrorText(e);
    }
    if (isClosed) return problem;
    if (problem == null) {
      await load();
    } else {
      emit(TtFirmBanksState(loading: false, banks: state.banks));
    }
    return problem;
  }
}
