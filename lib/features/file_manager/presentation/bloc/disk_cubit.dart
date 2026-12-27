import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';

class DiskState extends Equatable {
  const DiskState({
    this.view = const DiskView(),
    this.found,
    this.query = '',
    this.hidden = false,
    this.sort = FileSort.name,
    this.descending = false,
    this.selected = const {},
    this.loading = true,
    this.busy = false,
    this.error,
  });

  final DiskView view;
  final DiskSearch? found;
  final String query;
  final bool hidden;
  final FileSort sort;
  final bool descending;
  final Set<String> selected;
  final bool loading;
  final bool busy;
  final String? error;

  bool get searching => query.trim().isNotEmpty;

  List<DiskItem> get items => sortDisk(
    searching ? found?.items ?? const [] : view.items,
    sort,
    descending: descending,
  );

  List<DiskItem> get chosen => [
    for (final item in items)
      if (selected.contains(item.id)) item,
  ];

  DiskState copyWith({
    DiskView? view,
    DiskSearch? Function()? found,
    String? query,
    bool? hidden,
    FileSort? sort,
    bool? descending,
    Set<String>? selected,
    bool? loading,
    bool? busy,
    String? Function()? error,
  }) => DiskState(
    view: view ?? this.view,
    found: found == null ? this.found : found(),
    query: query ?? this.query,
    hidden: hidden ?? this.hidden,
    sort: sort ?? this.sort,
    descending: descending ?? this.descending,
    selected: selected ?? this.selected,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    view,
    found,
    query,
    hidden,
    sort,
    descending,
    selected,
    loading,
    busy,
    error,
  ];
}

class DiskCubit extends Cubit<DiskState> {
  DiskCubit({
    required DiskRepository repository,
    this.delay = const Duration(milliseconds: 350),
  }) : _repository = repository,
       super(const DiskState());

  final DiskRepository _repository;
  final Duration delay;
  Timer? _timer;
  int _request = 0;
  String? _target;

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }

  Future<void> open(String? folderId) {
    _timer?.cancel();
    _target = folderId;
    emit(state.copyWith(query: '', found: () => null, selected: const {}));
    return refresh();
  }

  Future<void> up() => open(
    state.view.path.length < 2
        ? null
        : state.view.path[state.view.path.length - 2].id,
  );

  Future<void> refresh() async {
    if (isClosed) return;
    final request = ++_request;
    final query = state.query.trim();
    emit(state.copyWith(loading: true, error: () => null));
    try {
      if (query.isEmpty) {
        final view = await _repository.browse(_target, hidden: state.hidden);
        if (isClosed || request != _request) return;
        emit(state.copyWith(view: view, loading: false));
      } else {
        final found = await _repository.search(
          query,
          folderId: _target,
          hidden: state.hidden,
        );
        if (isClosed || request != _request) return;
        emit(state.copyWith(found: () => found, loading: false));
      }
      _keepSelection();
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  void _keepSelection() {
    if (state.selected.isEmpty) return;
    emit(state.copyWith(selected: {for (final item in state.chosen) item.id}));
  }

  void search(String query) {
    _timer?.cancel();
    _request++;
    emit(
      state.copyWith(
        query: query,
        found: () => null,
        selected: const {},
        loading: query.trim().isNotEmpty || _target != state.view.folderId,
        error: () => null,
      ),
    );
    if (state.loading) _timer = Timer(delay, refresh);
  }

  void order(FileSort sort) => emit(
    state.copyWith(
      sort: sort,
      descending: sort == state.sort
          ? !state.descending
          : sort != FileSort.name,
    ),
  );

  Future<void> showHidden(bool hidden) {
    emit(state.copyWith(hidden: hidden));
    return refresh();
  }

  void toggle(DiskItem item) {
    final selected = {...state.selected};
    if (!selected.remove(item.id)) {
      if (selected.length >= diskSelectionLimit) return;
      selected.add(item.id);
    }
    emit(state.copyWith(selected: selected));
  }

  void selectAll() => emit(
    state.copyWith(
      selected: {
        for (final item in state.items.take(diskSelectionLimit)) item.id,
      },
    ),
  );

  void clearSelection() => emit(state.copyWith(selected: const {}));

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
    emit(
      state.copyWith(
        busy: false,
        selected: error == null ? const {} : state.selected,
      ),
    );
    if (error == null) await refresh();
    return error;
  }
}
