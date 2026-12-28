import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/camera_data.dart';
import '../../domain/repositories/camera_repository.dart';
import '../../domain/utils/camera_logic.dart';

enum CameraWork { reloading, importing }

class CameraState extends Equatable {
  const CameraState({
    this.status,
    this.failed = false,
    this.work,
    this.revision = 0,
    this.message,
  });

  final CameraStatus? status;
  final bool failed;
  final CameraWork? work;
  final int revision;
  final ({int id, String text})? message;

  bool get reloading =>
      work == CameraWork.reloading || (status?.loading ?? false);

  bool get busy => work != null || reloading;

  CameraState copyWith({
    CameraStatus? status,
    bool? failed,
    CameraWork? Function()? work,
    int? revision,
    String? message,
  }) => CameraState(
    status: status ?? this.status,
    failed: failed ?? this.failed,
    work: work == null ? this.work : work(),
    revision: revision ?? this.revision,
    message: message == null
        ? this.message
        : (id: (this.message?.id ?? 0) + 1, text: message),
  );

  @override
  List<Object?> get props => [status, failed, work, revision, message];
}

class CameraCubit extends Cubit<CameraState> {
  CameraCubit(
    this._repository, {
    this.idlePause = const Duration(seconds: 60),
    this.busyPause = const Duration(seconds: 3),
  }) : super(const CameraState());

  final CameraRepository _repository;
  final Duration idlePause;
  final Duration busyPause;

  Timer? _timer;
  bool _active = false;
  int _request = 0;

  Future<void> resume() {
    _active = true;
    return refresh();
  }

  void pause() {
    _active = false;
    _timer?.cancel();
  }

  void _schedule() {
    _timer?.cancel();
    if (!_active || isClosed) return;
    _timer = Timer(state.reloading ? busyPause : idlePause, refresh);
  }

  Future<void> refresh() async {
    final request = ++_request;
    _timer?.cancel();
    try {
      final status = await _repository.status();
      if (isClosed || request != _request) return;
      final finished = state.work == CameraWork.reloading && !status.loading;
      emit(
        state.copyWith(
          status: status,
          failed: false,
          work: finished ? () => null : null,
          revision: finished && status.loadError == null
              ? state.revision + 1
              : null,
          message: finished ? cameraReloadText(status) : null,
        ),
      );
    } catch (_) {
      if (isClosed || request != _request) return;
      emit(state.copyWith(failed: true));
    }
    _schedule();
  }

  Future<void> reload({
    required String dateFrom,
    required String dateTo,
  }) async {
    if (state.busy) return;
    _request++;
    _timer?.cancel();
    emit(state.copyWith(work: () => CameraWork.reloading));
    try {
      await _repository.reload(dateFrom: dateFrom, dateTo: dateTo);
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(work: () => null, message: userErrorText(error)));
    }
    _schedule();
  }

  Future<void> importCsv({
    required String path,
    required String name,
    required int size,
  }) async {
    if (state.busy) return;
    if (cameraCsvProblem(name, size) case final problem?) {
      emit(state.copyWith(message: problem));
      return;
    }
    emit(state.copyWith(work: () => CameraWork.importing));
    try {
      final result = await _repository.importCsv(path: path, name: name);
      if (isClosed) return;
      emit(
        state.copyWith(
          work: () => null,
          revision: result.mapped > 0 ? state.revision + 1 : null,
          message: cameraImportText(result),
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(work: () => null, message: userErrorText(error)));
    }
    await refresh();
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
