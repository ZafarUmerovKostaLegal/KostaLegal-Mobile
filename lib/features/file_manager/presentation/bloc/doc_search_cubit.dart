import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';

class DocSearchState extends Equatable {
  const DocSearchState({
    this.query = '',
    this.kind,
    this.result,
    this.loading = false,
    this.error,
  });

  final String query;
  final FileKind? kind;
  final DocSearch? result;
  final bool loading;
  final String? error;

  bool get idle => query.trim().isEmpty && kind == null;

  @override
  List<Object?> get props => [query, kind, result, loading, error];
}

class DocSearchCubit extends Cubit<DocSearchState> {
  DocSearchCubit({
    required MattersRepository repository,
    this.delay = const Duration(milliseconds: 400),
  }) : _repository = repository,
       super(const DocSearchState());

  final MattersRepository _repository;
  final Duration delay;
  Timer? _timer;
  int _request = 0;

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }

  void search(String query) => _change(query, state.kind);

  void filter(FileKind? kind) => _change(state.query, kind);

  void _change(String query, FileKind? kind) {
    _timer?.cancel();
    _request++;
    final next = DocSearchState(query: query, kind: kind);
    emit(
      DocSearchState(
        query: query,
        kind: kind,
        result: next.idle ? null : state.result,
        loading: !next.idle,
      ),
    );
    if (!next.idle) _timer = Timer(delay, refresh);
  }

  Future<void> refresh() async {
    if (isClosed || state.idle) return;
    final request = ++_request;
    final DocSearchState(:query, :kind, :result) = state;
    emit(
      DocSearchState(query: query, kind: kind, result: result, loading: true),
    );
    try {
      final found = await _repository.search(query.trim(), kind: kind);
      if (isClosed || request != _request) return;
      emit(DocSearchState(query: query, kind: kind, result: found));
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(
        DocSearchState(
          query: query,
          kind: kind,
          result: result,
          error: userErrorText(e),
        ),
      );
    }
  }
}
