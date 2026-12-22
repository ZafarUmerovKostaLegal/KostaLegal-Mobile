import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_invoice.dart';
import '../../domain/repositories/tt_invoices_repository.dart';

class TtInvoiceListState extends Equatable {
  const TtInvoiceListState({
    this.items = const [],
    this.total = 0,
    this.blocked = false,
    this.loading = true,
    this.loadingMore = false,
    this.error,
    this.filters = const TtInvoiceFilters(),
    this.directory = const TtInvoiceDirectory(),
    this.busy = const {},
    this.message,
    this.messageId = 0,
  });

  final List<TtInvoice> items;
  final int total;
  final bool blocked;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final TtInvoiceFilters filters;
  final TtInvoiceDirectory directory;
  final Set<String> busy;
  final String? message;
  final int messageId;

  bool get hasMore => items.length < total;

  TtInvoiceListState copyWith({
    List<TtInvoice>? items,
    int? total,
    bool? blocked,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
    TtInvoiceFilters? filters,
    TtInvoiceDirectory? directory,
    Set<String>? busy,
    String? message,
  }) => TtInvoiceListState(
    items: items ?? this.items,
    total: total ?? this.total,
    blocked: blocked ?? this.blocked,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
    filters: filters ?? this.filters,
    directory: directory ?? this.directory,
    busy: busy ?? this.busy,
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
  );

  @override
  List<Object?> get props => [
    items,
    total,
    blocked,
    loading,
    loadingMore,
    error,
    filters,
    directory,
    busy,
    message,
    messageId,
  ];
}

class TtInvoiceListCubit extends Cubit<TtInvoiceListState> {
  TtInvoiceListCubit(this._repository) : super(const TtInvoiceListState());

  final TtInvoicesRepository _repository;
  int _token = 0;

  Future<void> start() => Future.wait([load(), _loadDirectory()]);

  Future<void> _loadDirectory() async {
    try {
      final directory = await _repository.loadDirectory();
      if (!isClosed) emit(state.copyWith(directory: directory));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(message: userErrorText(e)));
    }
  }

  Future<void> refresh() => Future.wait([
    load(silent: true),
    if (state.directory.clients.isEmpty) _loadDirectory(),
  ]);

  Future<void> load({bool silent = false}) async {
    final token = ++_token;
    emit(
      state.copyWith(
        loading: !silent || state.error != null,
        loadingMore: false,
        error: () => null,
      ),
    );
    try {
      final page = await _repository.listDrafts(state.filters);
      if (isClosed || token != _token) return;
      emit(
        state.copyWith(
          items: page.items,
          total: page.total,
          blocked: page.blocked,
          loading: false,
        ),
      );
    } catch (e) {
      if (isClosed || token != _token) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || state.loading || !state.hasMore) return;
    final token = _token;
    emit(state.copyWith(loadingMore: true));
    try {
      final page = await _repository.listDrafts(
        state.filters,
        offset: state.items.length,
      );
      if (isClosed || token != _token) return;
      final known = {for (final i in state.items) i.id};
      final fresh = [
        for (final i in page.items)
          if (!known.contains(i.id)) i,
      ];
      emit(
        state.copyWith(
          items: [...state.items, ...fresh],
          total: fresh.isEmpty ? state.items.length : page.total,
          loadingMore: false,
        ),
      );
    } catch (e) {
      if (isClosed || token != _token) return;
      emit(state.copyWith(loadingMore: false, message: userErrorText(e)));
    }
  }

  Future<void> apply(TtInvoiceFilters filters) async {
    if (filters == state.filters) return;
    emit(state.copyWith(filters: filters));
    await load();
  }

  Future<void> delete(TtInvoice invoice) async {
    if (state.busy.contains(invoice.id)) return;
    emit(state.copyWith(busy: {...state.busy, invoice.id}));
    Set<String> released() => {...state.busy}..remove(invoice.id);
    try {
      await _repository.delete(invoice.id);
      if (isClosed) return;
      emit(
        state.copyWith(
          items: [
            for (final i in state.items)
              if (i.id != invoice.id) i,
          ],
          total: state.total > 0 ? state.total - 1 : 0,
          busy: released(),
          message: 'Черновик удалён',
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(busy: released(), message: userErrorText(e)));
    }
  }
}
