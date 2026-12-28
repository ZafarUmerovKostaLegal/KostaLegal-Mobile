import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/corr_letter.dart';
import '../../domain/corr_logic.dart';
import '../../domain/corr_models.dart';
import '../../domain/corr_repository.dart';

class CorrListState extends Equatable {
  const CorrListState({
    this.direction = CorrDirection.incoming,
    this.tab = CorrTab.all,
    this.search = '',
    this.filter = const CorrFilter(),
    this.stats = const CorrStats(),
    this.items = const [],
    this.total = 0,
    this.loading = true,
    this.loadingMore = false,
    this.error,
  });

  final CorrDirection direction;
  final CorrTab tab;
  final String search;
  final CorrFilter filter;
  final CorrStats stats;
  final List<CorrDocument> items;
  final int total;
  final bool loading;
  final bool loadingMore;
  final String? error;

  bool get hasMore => items.length < total;

  CorrListState copyWith({
    CorrDirection? direction,
    CorrTab? tab,
    String? search,
    CorrFilter? filter,
    CorrStats? stats,
    List<CorrDocument>? items,
    int? total,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
  }) => CorrListState(
    direction: direction ?? this.direction,
    tab: tab ?? this.tab,
    search: search ?? this.search,
    filter: filter ?? this.filter,
    stats: stats ?? this.stats,
    items: items ?? this.items,
    total: total ?? this.total,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    direction,
    tab,
    search,
    filter,
    stats,
    items,
    total,
    loading,
    loadingMore,
    error,
  ];
}

typedef CorrCreated = ({CorrDocument? document, String? error});

class CorrListCubit extends Cubit<CorrListState> {
  CorrListCubit({
    required CorrRepository repository,
    required this.user,
    bool attention = false,
    CorrDirection direction = CorrDirection.incoming,
    Stream<void> changes = const Stream.empty(),
    Duration searchDelay = const Duration(milliseconds: 350),
  }) : _repository = repository,
       _searchDelay = searchDelay,
       super(
         CorrListState(
           direction: direction,
           tab: attention && hasCorrAttention(user)
               ? CorrTab.attention
               : CorrTab.all,
         ),
       ) {
    _changes = changes.listen((_) => load());
  }

  final CorrRepository _repository;
  final User? user;
  final Duration _searchDelay;
  late final StreamSubscription<void> _changes;
  Timer? _searchTimer;
  int _request = 0;
  bool _moreFailed = false;

  @override
  Future<void> close() async {
    _searchTimer?.cancel();
    await _changes.cancel();
    return super.close();
  }

  Future<CorrPage> _page(int skip) => _repository.list(
    corrQuery(
      direction: state.direction,
      tab: state.tab,
      skip: skip,
      userId: user?.id,
      search: state.search,
      filter: state.filter,
    ),
  );

  Future<void> load() async {
    if (isClosed) return;
    final request = ++_request;
    _moreFailed = false;
    bool stale() => isClosed || request != _request;
    emit(state.copyWith(loading: true, loadingMore: false, error: () => null));
    unawaited(_loadStats());
    try {
      final page = await _page(0);
      if (stale()) return;
      emit(
        state.copyWith(items: page.items, total: page.total, loading: false),
      );
    } catch (e) {
      if (stale()) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> _loadStats() async {
    if (!hasCorrAttention(user)) return;
    try {
      final stats = await _repository.stats();
      if (!isClosed) emit(state.copyWith(stats: stats));
    } catch (_) {
      return;
    }
  }

  Future<void> loadMore() async {
    if (isClosed || state.loading || state.loadingMore || !state.hasMore) {
      return;
    }
    final request = _request;
    _moreFailed = false;
    bool stale() => isClosed || request != _request;
    emit(state.copyWith(loadingMore: true, error: () => null));
    try {
      final page = await _page(state.items.length);
      if (stale()) return;
      final known = {for (final item in state.items) item.id};
      final fresh = [
        for (final item in page.items)
          if (known.add(item.id)) item,
      ];
      final items = [...state.items, ...fresh];
      emit(
        state.copyWith(
          items: items,
          total: fresh.isEmpty ? items.length : page.total,
          loadingMore: false,
        ),
      );
    } catch (e) {
      if (stale()) return;
      _moreFailed = true;
      emit(state.copyWith(loadingMore: false, error: () => userErrorText(e)));
    }
  }

  Future<void> retry() => _moreFailed ? loadMore() : load();

  Future<void> _show(CorrListState next) {
    if (isClosed) return Future.value();
    emit(next.copyWith(items: const [], total: 0));
    return load();
  }

  void selectDirection(CorrDirection direction) {
    if (direction == state.direction) return;
    _show(
      state.copyWith(
        direction: direction,
        tab: state.stats.of(direction) > 0 ? CorrTab.attention : CorrTab.all,
      ),
    );
  }

  void selectTab(CorrTab tab) {
    if (tab != state.tab) _show(state.copyWith(tab: tab));
  }

  void showAttention(CorrDirection direction) =>
      _show(state.copyWith(direction: direction, tab: CorrTab.attention));

  void setFilter(CorrFilter filter) {
    if (filter != state.filter) _show(state.copyWith(filter: filter));
  }

  void setSearch(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDelay, () {
      if (text.trim() != state.search) {
        _show(state.copyWith(search: text.trim()));
      }
    });
  }

  Future<CorrCreated> create(CorrDraft draft, CorrFormKind kind) async {
    final CorrDocument document;
    try {
      document = await switch (kind) {
        CorrFormKind.incoming => _repository.registerIncoming(draft),
        CorrFormKind.outgoing => _repository.registerOutgoing(draft),
        CorrFormKind.review => _repository.createDraft(draft),
      };
    } catch (e) {
      return (document: null, error: userErrorText(e));
    }
    var result = (document: document, error: null as String?);
    final partner = draft.partner;
    if (kind == CorrFormKind.review && partner != null) {
      try {
        final sent = await _repository.submitReview(document.id, partner.id);
        result = (document: sent, error: null);
      } catch (e) {
        result = (document: document, error: userErrorText(e));
      }
    }
    unawaited(
      _show(state.copyWith(direction: kind.direction, tab: CorrTab.all)),
    );
    return result;
  }

  Future<CorrCreated> writeLetter(CorrLetter letter, {String? draftId}) async {
    CorrDocument? document;
    String? error;
    try {
      document = draftId == null
          ? await _repository.createDraft(letter.draft)
          : await _repository.updateDraft(draftId, letter.draft);
      document = await _repository.attachLetter(document.id, letter);
    } catch (e) {
      error = userErrorText(e);
    }
    if (document != null) {
      unawaited(
        _show(
          state.copyWith(direction: CorrDirection.outgoing, tab: CorrTab.all),
        ),
      );
    }
    return (document: document, error: error);
  }

  Future<String?> archive(CorrDocument document) =>
      _remove(() => _repository.archive(document.id));

  Future<String?> delete(CorrDocument document) =>
      _remove(() => _repository.delete(document.id));

  Future<String?> _remove(Future<void> Function() run) async {
    try {
      await run();
    } catch (e) {
      return userErrorText(e);
    }
    unawaited(load());
    return null;
  }
}
