import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';

enum UploadStatus { queued, active, done, duplicate, failed, canceled }

class UploadItem extends Equatable {
  const UploadItem({
    required this.id,
    required this.file,
    required this.target,
    required this.place,
    this.status = UploadStatus.queued,
    this.sent = 0,
    this.message = '',
    this.allowDuplicate = false,
  });

  final int id;
  final PickedFile file;
  final UploadTarget target;
  final String place;
  final UploadStatus status;
  final int sent;
  final String message;
  final bool allowDuplicate;

  bool get running =>
      status == UploadStatus.queued || status == UploadStatus.active;

  UploadItem next(
    UploadStatus status, {
    int? sent,
    String message = '',
    bool? allowDuplicate,
  }) => UploadItem(
    id: id,
    file: file,
    target: target,
    place: place,
    status: status,
    sent: sent ?? this.sent,
    message: message,
    allowDuplicate: allowDuplicate ?? this.allowDuplicate,
  );

  @override
  List<Object?> get props => [id, status, sent, message, allowDuplicate];
}

class UploadsState extends Equatable {
  const UploadsState([this.items = const []]);

  final List<UploadItem> items;

  int get running => items.where((item) => item.running).length;

  double get progress {
    var total = 0;
    var sent = 0;
    for (final item in items) {
      if (item.status == UploadStatus.canceled) continue;
      total += item.file.size;
      sent += item.running ? item.sent : item.file.size;
    }
    return total == 0 ? 0 : (sent / total).clamp(0, 1);
  }

  bool finishedSince(UploadsState before, bool Function(UploadTarget) match) {
    final open = {
      for (final item in before.items)
        if (item.running) item.id,
    };
    return items.any(
      (item) =>
          item.status == UploadStatus.done &&
          open.contains(item.id) &&
          match(item.target),
    );
  }

  @override
  List<Object?> get props => [items];
}

class UploadsCubit extends Cubit<UploadsState> {
  UploadsCubit({required FileUploads uploads})
    : _uploads = uploads,
      super(const UploadsState());

  final FileUploads _uploads;
  final _sessions = <int, UploadSession>{};
  int? _owner;
  int _next = 0;
  bool _pumping = false;

  void attach(int? userId) {
    if (_owner == userId) return;
    _owner = userId;
    for (final session in _sessions.values) {
      session.canceled = true;
    }
    _sessions.clear();
    emit(const UploadsState());
  }

  void add(
    List<PickedFile> files,
    UploadTarget target, {
    required String place,
  }) {
    emit(
      UploadsState([
        ...state.items,
        for (final file in files)
          UploadItem(id: _next++, file: file, target: target, place: place),
      ]),
    );
    unawaited(_pump());
  }

  UploadItem? _item(int id) =>
      state.items.where((item) => item.id == id).firstOrNull;

  void _put(UploadItem next) {
    if (isClosed) return;
    emit(
      UploadsState([
        for (final item in state.items) item.id == next.id ? next : item,
      ]),
    );
  }

  Future<void> cancel(int id) async {
    final item = _item(id);
    if (item == null || !item.running) return;
    final session = _sessions.remove(id);
    _put(item.next(UploadStatus.canceled, message: 'Отменено'));
    if (session != null) await _drop(item.target, session);
  }

  Future<void> _drop(UploadTarget target, UploadSession session) async {
    try {
      await _uploads.discard(target, session);
    } catch (_) {
      session.canceled = true;
    }
  }

  void retry(int id) {
    final item = _item(id);
    if (item == null || item.running) return;
    _put(
      item.next(
        UploadStatus.queued,
        allowDuplicate: item.status == UploadStatus.duplicate ? true : null,
      ),
    );
    unawaited(_pump());
  }

  void clear() => emit(
    UploadsState([
      for (final item in state.items)
        if (item.running) item,
    ]),
  );

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (!isClosed) {
        final item = state.items
            .where((item) => item.status == UploadStatus.queued)
            .firstOrNull;
        if (item == null) return;
        await _send(item);
      }
    } finally {
      _pumping = false;
    }
  }

  Future<void> _send(UploadItem item) async {
    final session = _sessions.putIfAbsent(item.id, UploadSession.new);
    bool current() =>
        !isClosed &&
        !session.canceled &&
        _item(item.id)?.status == UploadStatus.active;
    _put(item.next(UploadStatus.active));
    try {
      final result = await _uploads.upload(
        item.target,
        item.file,
        session,
        allowDuplicate: item.allowDuplicate,
        onProgress: (sent) {
          if (current()) {
            _put(_item(item.id)!.next(UploadStatus.active, sent: sent));
          }
        },
      );
      _sessions.remove(item.id);
      if (!current()) return;
      _put(
        _item(item.id)!.next(
          result.outcome == UploadOutcome.duplicate
              ? UploadStatus.duplicate
              : UploadStatus.done,
          sent: item.file.size,
          message: result.outcome == UploadOutcome.duplicate
              ? '${result.outcome.label}: «${result.name}»'
              : result.outcome.label,
        ),
      );
    } on UploadCanceled {
      if (session.remoteId != null) await _drop(item.target, session);
    } catch (e) {
      if (current()) {
        _put(
          _item(item.id)!.next(UploadStatus.failed, message: userErrorText(e)),
        );
      }
    }
  }
}
