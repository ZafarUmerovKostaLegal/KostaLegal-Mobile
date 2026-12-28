import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/files_admin_repository.dart';

const AuditFilter emptyAudit = (
  query: '',
  actions: {},
  userId: null,
  matterId: null,
);

class AuditState extends Equatable {
  const AuditState({
    this.items = const [],
    this.total = 0,
    this.offset = 0,
    this.loading = true,
    this.loadingMore = false,
    this.error,
  });

  final List<AuditEvent> items;
  final int total;
  final int offset;
  final bool loading;
  final bool loadingMore;
  final String? error;

  bool get hasMore => items.isNotEmpty && offset < total;

  @override
  List<Object?> get props => [
    items,
    total,
    offset,
    loading,
    loadingMore,
    error,
  ];
}

class AuditCubit extends Cubit<AuditState> {
  AuditCubit({required FilesAdminRepository repository})
    : _repository = repository,
      super(const AuditState());

  final FilesAdminRepository _repository;
  AuditFilter _filter = emptyAudit;
  int _request = 0;

  Future<void> filter(AuditFilter filter) {
    _filter = filter;
    return load();
  }

  Future<void> load() => _fetch(0);

  Future<void> more() async {
    if (!state.hasMore || state.loading || state.loadingMore) return;
    await _fetch(state.offset);
  }

  Future<void> _fetch(int offset) async {
    if (isClosed) return;
    final request = ++_request;
    emit(
      AuditState(
        items: state.items,
        total: state.total,
        offset: state.offset,
        loading: offset == 0,
        loadingMore: offset > 0,
      ),
    );
    try {
      final page = await _repository.audit(
        _filter,
        limit: auditPageSize,
        offset: offset,
      );
      if (isClosed || request != _request) return;
      final known = offset == 0
          ? const <String>{}
          : {for (final event in state.items) event.id};
      emit(
        AuditState(
          items: [
            if (offset > 0) ...state.items,
            for (final event in page.items)
              if (!known.contains(event.id)) event,
          ],
          total: page.items.isEmpty ? offset : page.total,
          offset: offset + page.items.length,
          loading: false,
        ),
      );
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(
        AuditState(
          items: state.items,
          total: state.total,
          offset: state.offset,
          loading: false,
          error: userErrorText(e),
        ),
      );
    }
  }
}
