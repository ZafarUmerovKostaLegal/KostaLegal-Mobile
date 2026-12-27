import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';

class FilesLoadState<T> extends Equatable {
  const FilesLoadState({this.data, this.loading = true, this.error});

  final T? data;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [data, loading, error];
}

class FilesLoadCubit<T> extends Cubit<FilesLoadState<T>> {
  FilesLoadCubit(this._fetch) : super(FilesLoadState<T>());

  Future<T> Function() _fetch;
  int _request = 0;

  void source(Future<T> Function() fetch) {
    _fetch = fetch;
    load();
  }

  Future<void> load() async {
    if (isClosed) return;
    final request = ++_request;
    emit(FilesLoadState(data: state.data));
    try {
      final data = await _fetch();
      if (isClosed || request != _request) return;
      emit(FilesLoadState(data: data, loading: false));
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(
        FilesLoadState(
          data: state.data,
          loading: false,
          error: userErrorText(e),
        ),
      );
    }
  }

  Future<String?> run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      return userErrorText(e);
    }
    await load();
    return null;
  }
}
