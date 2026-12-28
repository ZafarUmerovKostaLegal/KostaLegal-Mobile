import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';

class MatterState extends Equatable {
  const MatterState({
    this.view,
    this.query = '',
    this.sort = FileSort.name,
    this.descending = false,
    this.filter = const DocFilter(),
    this.loading = true,
    this.busy = false,
    this.error,
  });

  final MatterView? view;
  final String query;
  final FileSort sort;
  final bool descending;
  final DocFilter filter;
  final bool loading;
  final bool busy;
  final String? error;

  List<FolderNode> get folders => [
    for (final folder in foldersIn(view?.folders ?? const [], view?.folderId))
      if (query.trim().isEmpty || fileMatches(folder.name, query.trim()))
        folder,
  ];

  List<MatterDoc> get documents => sortDocs(
    [
      for (final doc in view?.documents ?? const <MatterDoc>[])
        if (filter.accepts(doc, DateTime.now()) &&
            (query.trim().isEmpty ||
                fileMatches(
                  '${doc.name} ${doc.description} ${doc.number} ${doc.created.name}',
                  query.trim(),
                )))
          doc,
    ],
    sort,
    descending: descending,
  );

  MatterState copyWith({
    MatterView? view,
    String? query,
    FileSort? sort,
    bool? descending,
    DocFilter? filter,
    bool? loading,
    bool? busy,
    String? Function()? error,
  }) => MatterState(
    view: view ?? this.view,
    query: query ?? this.query,
    sort: sort ?? this.sort,
    descending: descending ?? this.descending,
    filter: filter ?? this.filter,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    view,
    query,
    sort,
    descending,
    filter,
    loading,
    busy,
    error,
  ];
}

class MatterCubit extends Cubit<MatterState> {
  MatterCubit({
    required MattersRepository repository,
    required this.matterId,
    String? folderId,
  }) : _repository = repository,
       _target = folderId,
       super(const MatterState());

  final MattersRepository _repository;
  final String matterId;
  String? _target;
  int _request = 0;

  Future<void> open(String? folderId) {
    _target = folderId;
    emit(state.copyWith(query: ''));
    return refresh();
  }

  Future<void> up() {
    final path = state.view?.path ?? const [];
    return open(path.length < 2 ? null : path[path.length - 2].id);
  }

  Future<void> refresh() async {
    if (isClosed) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final view = await _repository.browse(matterId, _target);
      if (isClosed || request != _request) return;
      emit(state.copyWith(view: view, loading: false));
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  void search(String query) => emit(state.copyWith(query: query));

  void filter(DocFilter filter) => emit(state.copyWith(filter: filter));

  void order(FileSort sort) => emit(
    state.copyWith(
      sort: sort,
      descending: sort == state.sort
          ? !state.descending
          : sort != FileSort.name,
    ),
  );

  Future<String?> run(Future<void> Function() action) async {
    if (state.busy) return 'Дождитесь завершения предыдущего действия';
    emit(state.copyWith(busy: true));
    String? error;
    try {
      await action();
    } catch (e) {
      error = userErrorText(e);
    }
    if (isClosed) return error;
    emit(state.copyWith(busy: false));
    if (error == null) await refresh();
    return error;
  }
}
