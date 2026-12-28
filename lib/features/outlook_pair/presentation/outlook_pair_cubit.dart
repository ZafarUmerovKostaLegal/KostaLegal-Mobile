import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/exceptions.dart';
import '../domain/outlook_pair.dart';

enum PairPhase { input, done, denied }

const pairNotFound =
    'Код не найден или устарел. Запросите новый код в Outlook.';
const pairFailed = 'Не удалось подтвердить вход. Попробуйте ещё раз.';
const pairDenyFailed =
    'Не удалось отменить код. Попробуйте ещё раз и никому не сообщайте число.';

class OutlookPairState extends Equatable {
  const OutlookPairState({
    this.code = '',
    this.request,
    this.phase = PairPhase.input,
    this.number = '',
    this.busy = false,
    this.error,
  });

  final String code;
  final PairRequest? request;
  final PairPhase phase;
  final String number;
  final bool busy;
  final String? error;

  bool get ready => isPairCodeReady(code);

  OutlookPairState _with({bool busy = false, String? error}) =>
      OutlookPairState(
        code: code,
        request: request,
        phase: phase,
        number: number,
        busy: busy,
        error: error,
      );

  @override
  List<Object?> get props => [code, request, phase, number, busy, error];
}

class OutlookPairCubit extends Cubit<OutlookPairState> {
  OutlookPairCubit(this._repository) : super(const OutlookPairState());

  final OutlookPairRepository _repository;

  Future<void> setCode(String raw) async {
    final code = cleanPairCode(raw);
    if (code == state.code || state.busy) return;
    final typed = OutlookPairState(code: code);
    emit(typed);
    if (!typed.ready) return;
    PairRequest? request;
    try {
      request = await _repository.request(code);
    } catch (_) {
      return;
    }
    if (isClosed || state != typed) return;
    emit(
      OutlookPairState(
        code: code,
        request: request,
        error: request == null ? pairNotFound : null,
      ),
    );
  }

  Future<void> confirm() async {
    if (!state.ready || state.busy) return;
    emit(state._with(busy: true));
    String? number;
    String? error;
    try {
      number = await _repository.confirm(state.code);
      error = switch (number) {
        null => pairNotFound,
        '' => pairFailed,
        _ => null,
      };
    } catch (e) {
      error = userErrorText(e);
    }
    if (isClosed) return;
    emit(
      error == null
          ? OutlookPairState(
              code: state.code,
              phase: PairPhase.done,
              number: number!,
            )
          : state._with(error: error),
    );
  }

  Future<void> deny() async {
    if (!state.ready || state.busy) return;
    emit(state._with(busy: true));
    try {
      await _repository.deny(state.code);
      if (isClosed) return;
      emit(OutlookPairState(code: state.code, phase: PairPhase.denied));
    } catch (_) {
      if (!isClosed) emit(state._with(error: pairDenyFailed));
    }
  }
}
