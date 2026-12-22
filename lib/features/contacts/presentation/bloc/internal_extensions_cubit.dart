import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/contacts_models.dart';
import '../../domain/contacts_repository.dart';

class InternalExtensionsState extends Equatable {
  const InternalExtensionsState({
    this.canManage = false,
    this.rows = const [],
    this.loading = true,
    this.error,
  });

  final bool canManage;
  final List<InternalExtension> rows;
  final bool loading;
  final String? error;

  InternalExtensionsState copyWith({
    List<InternalExtension>? rows,
    bool? loading,
    String? Function()? error,
  }) => InternalExtensionsState(
    canManage: canManage,
    rows: rows ?? this.rows,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [canManage, rows, loading, error];
}

class InternalExtensionsCubit extends Cubit<InternalExtensionsState> {
  InternalExtensionsCubit({
    required ContactsRepository repository,
    required bool canManage,
  }) : _repository = repository,
       super(InternalExtensionsState(canManage: canManage));

  final ContactsRepository _repository;

  void _emit(InternalExtensionsState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load() async {
    _emit(state.copyWith(loading: true, error: () => null));
    try {
      final rows = await _repository.extensions();
      _emit(state.copyWith(rows: rows, loading: false));
    } catch (e) {
      _emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<String?> save(String fullName, String extension, {int? id}) async {
    try {
      final saved = id == null
          ? await _repository.createExtension(fullName, extension)
          : await _repository.updateExtension(id, fullName, extension);
      _emit(
        state.copyWith(
          rows: [
            for (final row in state.rows)
              if (row.id != saved.id) row,
            saved,
          ],
        ),
      );
      return null;
    } catch (e) {
      return userErrorText(e);
    }
  }

  Future<String?> delete(int id) async {
    try {
      await _repository.deleteExtension(id);
      _emit(
        state.copyWith(
          rows: [
            for (final row in state.rows)
              if (row.id != id) row,
          ],
        ),
      );
      return null;
    } catch (e) {
      return userErrorText(e);
    }
  }
}
