import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/call_models.dart';
import '../../domain/call_repository.dart';

class CallFilesState extends Equatable {
  const CallFilesState({
    this.files = const [],
    this.loading = true,
    this.uploading = false,
    this.busyId,
    this.error,
  });

  final List<CallDayFile> files;
  final bool loading;
  final bool uploading;
  final String? busyId;
  final String? error;

  bool get busy => uploading || busyId != null;

  @override
  List<Object?> get props => [files, loading, uploading, busyId, error];
}

class CallFilesCubit extends Cubit<CallFilesState> {
  CallFilesCubit({
    required CallRepository repository,
    required this.day,
    required void Function(int count) onCount,
  }) : _repository = repository,
       _onCount = onCount,
       super(const CallFilesState());

  final CallRepository _repository;
  final DateTime day;
  final void Function(int count) _onCount;

  void _emit(CallFilesState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load() async {
    _emit(CallFilesState(files: state.files));
    try {
      final files = await _repository.files(day);
      _emit(CallFilesState(files: files, loading: false));
      _onCount(files.length);
    } catch (e) {
      _emit(
        CallFilesState(
          files: state.files,
          loading: false,
          error: userErrorText(e),
        ),
      );
    }
  }

  Future<void> upload(CallLocalFile file) async {
    if (state.busy) return;
    _emit(CallFilesState(files: state.files, loading: false, uploading: true));
    await _change(() async {
      final saved = await _repository.uploadFile(day, file);
      return [
        saved,
        for (final row in state.files)
          if (row.id != saved.id) row,
      ];
    });
  }

  Future<void> delete(CallDayFile file) async {
    if (state.busy) return;
    _emit(CallFilesState(files: state.files, loading: false, busyId: file.id));
    await _change(() async {
      await _repository.deleteFile(day, file.id);
      return [
        for (final row in state.files)
          if (row.id != file.id) row,
      ];
    });
  }

  Future<CallDocument?> download(CallDayFile file) async {
    if (state.busy) return null;
    _emit(CallFilesState(files: state.files, loading: false, busyId: file.id));
    try {
      final document = await _repository.downloadFile(day, file);
      _emit(CallFilesState(files: state.files, loading: false));
      return document;
    } catch (e) {
      _fail(e);
      return null;
    }
  }

  Future<void> _change(Future<List<CallDayFile>> Function() run) async {
    try {
      final files = await run();
      _emit(CallFilesState(files: files, loading: false));
      _onCount(files.length);
    } catch (e) {
      _fail(e);
    }
  }

  void _fail(Object error) => _emit(
    CallFilesState(
      files: state.files,
      loading: false,
      error: userErrorText(error),
    ),
  );
}
