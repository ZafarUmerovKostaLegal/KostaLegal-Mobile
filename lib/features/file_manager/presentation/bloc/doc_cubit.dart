import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';

class DocState extends Equatable {
  const DocState({
    this.detail,
    this.favorite = false,
    this.loading = true,
    this.busy,
    this.error,
  });

  final DocDetail? detail;
  final bool favorite;
  final bool loading;
  final String? busy;
  final String? error;

  DocState copyWith({
    DocDetail? detail,
    bool? favorite,
    bool? loading,
    String? Function()? busy,
    String? Function()? error,
  }) => DocState(
    detail: detail ?? this.detail,
    favorite: favorite ?? this.favorite,
    loading: loading ?? this.loading,
    busy: busy == null ? this.busy : busy(),
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [detail, favorite, loading, busy, error];
}

class DocCubit extends Cubit<DocState> {
  DocCubit({
    required MattersRepository repository,
    required FileUploads uploads,
    required this.doc,
  }) : _repository = repository,
       _uploads = uploads,
       super(DocState(favorite: doc.favorite));

  final MattersRepository _repository;
  final FileUploads _uploads;
  final MatterDoc doc;
  bool changed = false;
  int _request = 0;

  Future<void> load() async {
    if (isClosed) return;
    final request = ++_request;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final detail = await _repository.document(doc.id);
      if (isClosed || request != _request) return;
      emit(state.copyWith(detail: detail, loading: false));
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<String?> run(
    String key,
    Future<void> Function() action, {
    bool reload = true,
  }) async {
    if (state.busy != null) return 'Дождитесь завершения предыдущего действия';
    emit(state.copyWith(busy: () => key));
    String? error;
    try {
      await action();
      changed = true;
    } catch (e) {
      error = userErrorText(e);
    }
    if (isClosed) return error;
    emit(state.copyWith(busy: () => null));
    if (error == null && reload) await load();
    return error;
  }

  Future<String?> favorite() {
    final on = !state.favorite;
    return run('favorite', () async {
      await _repository.favorite(
        FavoriteKind.document,
        doc.id,
        matterId: doc.matterId,
        on: on,
      );
      if (!isClosed) emit(state.copyWith(favorite: on));
    }, reload: false);
  }

  Future<String?> checkin({PickedFile? file, String comment = ''}) =>
      run('checkin', () async {
        if (file == null || file.size <= fileMemoryLimit) {
          return _repository.checkin(doc.id, file: file, comment: comment);
        }
        await _uploads.upload(
          UploadTarget(
            matterId: doc.matterId,
            folderId: state.detail?.doc.folderId,
            documentId: doc.id,
            comment: comment,
          ),
          file,
          UploadSession(),
        );
        await _repository.checkin(doc.id);
      });
}
