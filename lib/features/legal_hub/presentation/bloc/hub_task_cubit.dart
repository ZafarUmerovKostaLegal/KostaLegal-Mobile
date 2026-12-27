import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';

const hubBusyAction = 'action';
const hubBusyEdit = 'edit';
const hubBusyComment = 'comment';
const hubBusyUpload = 'upload';
const hubBusyCheck = 'check';

String hubBusyFile(String id) => 'file-$id';

class HubTaskState extends Equatable {
  const HubTaskState({
    required this.detail,
    this.loaded = false,
    this.loading = true,
    this.busy,
    this.error,
  });

  final HubDetail detail;
  final bool loaded;
  final bool loading;
  final String? busy;
  final String? error;

  HubTask get task => detail.task;

  Set<HubAction> get actions => detail.actions ?? const {};

  HubTaskState copyWith({
    HubDetail? detail,
    bool? loaded,
    bool? loading,
    String? Function()? busy,
    String? Function()? error,
  }) => HubTaskState(
    detail: detail ?? this.detail,
    loaded: loaded ?? this.loaded,
    loading: loading ?? this.loading,
    busy: busy == null ? this.busy : busy(),
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [detail, loaded, loading, busy, error];
}

typedef HubSent = ({bool sent, String? error});

typedef HubOpened = ({HubContent? content, String? error});

class HubTaskCubit extends Cubit<HubTaskState> {
  HubTaskCubit({
    required HubRepository repository,
    required HubTask task,
    required void Function(HubTask task) onChanged,
    Stream<void> changes = const Stream.empty(),
    this.delay = const Duration(milliseconds: 600),
  }) : _repository = repository,
       _onChanged = onChanged,
       super(HubTaskState(detail: HubDetail(task: task))) {
    _changes = changes.listen((_) {
      _timer?.cancel();
      _timer = Timer(delay, load);
    });
  }

  final HubRepository _repository;
  final void Function(HubTask task) _onChanged;
  final Duration delay;
  late final StreamSubscription<void> _changes;
  Timer? _timer;
  int _version = 0;

  String get _id => state.task.id;

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _changes.cancel();
    return super.close();
  }

  Future<void> load() async {
    if (isClosed || state.busy != null) return;
    final version = ++_version;
    bool stale() => isClosed || version != _version;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final detail = await _repository.detail(_id);
      if (stale()) return;
      emit(state.copyWith(detail: detail, loaded: true, loading: false));
    } catch (e) {
      if (stale()) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<String?> _run(String busy, Future<HubDetail> Function() run) async {
    if (isClosed || state.busy != null) return null;
    _version++;
    emit(state.copyWith(busy: () => busy, loading: false));
    String? error;
    HubDetail? detail;
    try {
      detail = await run();
    } catch (e) {
      error = userErrorText(e);
    }
    if (detail != null) _onChanged(detail.task);
    if (isClosed) return error;
    emit(
      state.copyWith(
        busy: () => null,
        loaded: detail == null ? null : true,
        detail: detail?.withActions(detail.actions ?? state.detail.actions),
      ),
    );
    if (!state.loaded || (error != null && busy == hubBusyAction)) {
      unawaited(load());
    }
    return error;
  }

  Future<String?> act(HubAction action, {String comment = '', int? userId}) =>
      _run(
        hubBusyAction,
        () => _repository.act(_id, action, comment: comment, userId: userId),
      );

  Future<String?> patch(HubPatch patch) async {
    if (isClosed || state.busy != null) return null;
    _version++;
    emit(state.copyWith(busy: () => hubBusyEdit, loading: false));
    String? error;
    HubTask? task;
    try {
      task = await _repository.patch(_id, patch);
    } catch (e) {
      error = userErrorText(e);
    }
    if (task != null) _onChanged(task);
    if (isClosed) return error;
    final detail = state.detail;
    emit(
      state.copyWith(
        busy: () => null,
        detail: task == null
            ? null
            : HubDetail(
                task: task,
                comments: detail.comments,
                files: detail.files,
                checks: detail.checks,
                history: detail.history,
                actions: detail.actions,
              ),
      ),
    );
    await load();
    return error;
  }

  Future<String?> remind() =>
      _run(hubBusyAction, () => _repository.remind(_id));

  Future<HubSent> comment(String text, List<HubLocalFile> files) async {
    var sentText = false;
    String? problem;
    final error = await _run(hubBusyComment, () async {
      final sent = await _repository.comment(_id, text);
      sentText = true;
      if (files.isEmpty) return sent;
      try {
        return await _repository.upload(_id, files, commentId: sent.createdId);
      } catch (e) {
        problem =
            'Сообщение отправлено, но файлы не добавлены. '
            '${userErrorText(e)}';
        return sent;
      }
    });
    return (sent: sentText, error: error ?? problem);
  }

  Future<String?> upload(List<HubLocalFile> files, {String checkId = ''}) =>
      _run(
        hubBusyUpload,
        () => _repository.upload(_id, files, checkId: checkId),
      );

  Future<String?> deleteFile(HubFile file) => _run(hubBusyFile(file.id), () {
    return _repository
        .deleteFile(_id, file.id)
        .then((_) => _repository.detail(_id));
  });

  Future<HubOpened> open(HubFile file) async {
    if (isClosed || state.busy != null) return (content: null, error: null);
    emit(state.copyWith(busy: () => hubBusyFile(file.id)));
    HubOpened result;
    try {
      result = (content: await _repository.download(_id, file), error: null);
    } catch (e) {
      result = (content: null, error: userErrorText(e));
    }
    if (!isClosed) emit(state.copyWith(busy: () => null));
    return result;
  }

  Future<String?> addCheck(String label) =>
      _run(hubBusyCheck, () => _repository.addCheck(_id, label));

  Future<String?> toggleCheck(HubCheck check) => _run(
    hubBusyCheck,
    () => _repository.patchCheck(_id, check.id, done: !check.done),
  );

  Future<String?> renameCheck(HubCheck check, String label) => _run(
    hubBusyCheck,
    () => _repository.patchCheck(_id, check.id, label: label),
  );

  Future<String?> deleteCheck(HubCheck check) =>
      _run(hubBusyCheck, () => _repository.deleteCheck(_id, check.id));

  Future<String?> addNote(HubCheck check, String text) =>
      _run(hubBusyCheck, () => _repository.addNote(_id, check.id, text));

  Future<String?> deleteNote(HubCheck check, HubNote note) =>
      _run(hubBusyCheck, () => _repository.deleteNote(_id, check.id, note.id));
}
