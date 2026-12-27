import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/corr_models.dart';
import '../../domain/corr_repository.dart';

enum CorrAction { review, acknowledge, submit, upload, sign, comment, file }

class CorrCardState extends Equatable {
  const CorrCardState({
    required this.document,
    this.comments = const [],
    this.loading = true,
    this.commentsLoading = true,
    this.error,
    this.commentsError,
    this.action,
    this.fileId,
  });

  final CorrDocument document;
  final List<CorrComment> comments;
  final bool loading;
  final bool commentsLoading;
  final String? error;
  final String? commentsError;
  final CorrAction? action;
  final String? fileId;

  bool get busy => action != null;

  CorrCardState copyWith({
    CorrDocument? document,
    List<CorrComment>? comments,
    bool? loading,
    bool? commentsLoading,
    String? Function()? error,
    String? Function()? commentsError,
    CorrAction? Function()? action,
    String? fileId,
  }) => CorrCardState(
    document: document ?? this.document,
    comments: comments ?? this.comments,
    loading: loading ?? this.loading,
    commentsLoading: commentsLoading ?? this.commentsLoading,
    error: error == null ? this.error : error(),
    commentsError: commentsError == null ? this.commentsError : commentsError(),
    action: action == null ? this.action : action(),
    fileId: fileId,
  );

  @override
  List<Object?> get props => [
    document,
    comments,
    loading,
    commentsLoading,
    error,
    commentsError,
    action,
    fileId,
  ];
}

typedef CorrOpened = ({CorrContent? content, String? error});

class CorrCardCubit extends Cubit<CorrCardState> {
  CorrCardCubit({
    required CorrRepository repository,
    required CorrDocument document,
    required void Function() onChanged,
  }) : _repository = repository,
       _onChanged = onChanged,
       super(CorrCardState(document: document));

  final CorrRepository _repository;
  final void Function() _onChanged;

  String get _id => state.document.id;

  void _emit(CorrCardState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load() =>
      Future.wait([loadDocument(), loadComments()]).then((_) {});

  Future<void> loadDocument() async {
    _emit(state.copyWith(loading: true, error: () => null));
    try {
      final document = await _repository.document(_id);
      _emit(state.copyWith(document: document, loading: false));
    } catch (e) {
      _emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> loadComments() async {
    _emit(state.copyWith(commentsLoading: true, commentsError: () => null));
    try {
      final comments = await _repository.comments(_id);
      _emit(state.copyWith(comments: comments, commentsLoading: false));
    } catch (e) {
      _emit(
        state.copyWith(
          commentsLoading: false,
          commentsError: () => userErrorText(e),
        ),
      );
    }
  }

  Future<String?> _change(
    CorrAction action,
    Future<CorrDocument> Function() run,
  ) async {
    if (state.busy) return null;
    _emit(state.copyWith(action: () => action));
    try {
      final document = await run();
      _emit(state.copyWith(document: document, action: () => null));
      _onChanged();
      return null;
    } catch (e) {
      _emit(state.copyWith(action: () => null));
      return userErrorText(e);
    }
  }

  Future<String?> approve() =>
      _change(CorrAction.review, () => _repository.approve(_id));

  Future<String?> reject(String reason) =>
      _change(CorrAction.review, () => _repository.reject(_id, reason));

  Future<String?> acknowledge() =>
      _change(CorrAction.acknowledge, () => _repository.acknowledge(_id));

  Future<String?> submit(CorrPerson partner) => _change(
    CorrAction.submit,
    () => _repository.submitReview(_id, partner.id),
  );

  Future<String?> upload(CorrLocalFile file) => _change(
    CorrAction.upload,
    () => _repository.upload(_id, file, CorrFileKind.attachment),
  );

  Future<String?> sign(CorrLocalFile file) => _change(
    CorrAction.sign,
    () => _repository.upload(_id, file, CorrFileKind.signed),
  );

  Future<String?> comment(String text) async {
    if (state.busy) return null;
    _emit(state.copyWith(action: () => CorrAction.comment));
    try {
      final comment = await _repository.addComment(_id, text.trim());
      _emit(
        state.copyWith(
          comments: [...state.comments, comment],
          action: () => null,
        ),
      );
      _onChanged();
      return null;
    } catch (e) {
      _emit(state.copyWith(action: () => null));
      return userErrorText(e);
    }
  }

  Future<CorrOpened> open(CorrFile file, {required bool preview}) async {
    if (state.busy) return (content: null, error: null);
    _emit(state.copyWith(action: () => CorrAction.file, fileId: file.id));
    try {
      final content = preview
          ? await _repository.preview(_id, file)
          : await _repository.download(_id, file);
      return (content: content, error: null);
    } catch (e) {
      return (content: null, error: userErrorText(e));
    } finally {
      _emit(state.copyWith(action: () => null));
    }
  }
}
