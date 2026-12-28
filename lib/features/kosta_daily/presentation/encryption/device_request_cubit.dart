import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/chat_encryption.dart';
import '../../domain/repositories/chat_encryption_repository.dart';

sealed class DeviceRequestState extends Equatable {
  const DeviceRequestState();

  @override
  List<Object?> get props => const [];
}

class DeviceIdle extends DeviceRequestState {
  const DeviceIdle();
}

class DeviceAsk extends DeviceRequestState {
  const DeviceAsk(this.request);

  final ChatDeviceRequest request;

  @override
  List<Object?> get props => [request];
}

class DeviceWaiting extends DeviceRequestState {
  const DeviceWaiting(this.request);

  final ChatDeviceRequest request;

  @override
  List<Object?> get props => [request];
}

class DeviceNumberEntry extends DeviceRequestState {
  const DeviceNumberEntry(this.request, {this.tries = 0, this.busy = false});

  final ChatDeviceRequest request;
  final int tries;
  final bool busy;

  @override
  List<Object?> get props => [request, tries, busy];
}

class DeviceEnd extends DeviceRequestState {
  const DeviceEnd({required this.title, required this.text});

  final String title;
  final String text;

  @override
  List<Object?> get props => [title, text];
}

class DeviceRequestCubit extends Cubit<DeviceRequestState> {
  DeviceRequestCubit(this._repository) : super(const DeviceIdle()) {
    _sub = _repository.deviceSignals.listen((_) => unawaited(look()));
  }

  final ChatEncryptionRepository _repository;
  late final StreamSubscription<void> _sub;
  DeviceCancel? _flow;
  DeviceNumberCheck? _check;

  Future<void> look() async {
    if (state is! DeviceIdle && state is! DeviceAsk) return;
    try {
      final request = await _repository.waitingDevice();
      if (isClosed || (state is! DeviceIdle && state is! DeviceAsk)) return;
      emit(request == null ? const DeviceIdle() : DeviceAsk(request));
    } catch (_) {
      return;
    }
  }

  void _fail(Object error) => emit(
    DeviceEnd(title: 'Устройство не подключено', text: userErrorText(error)),
  );

  Future<void> accept() async {
    final current = state;
    if (current is! DeviceAsk) return;
    final flow = _flow = DeviceCancel();
    emit(DeviceWaiting(current.request));
    try {
      final check = await _repository.acceptDevice(current.request.id, flow);
      if (isClosed || flow.isCancelled) return;
      _check = check;
      emit(DeviceNumberEntry(current.request));
    } catch (error) {
      if (!isClosed && !flow.isCancelled) _fail(error);
    }
  }

  Future<void> submit(String typed) async {
    final current = state;
    final check = _check;
    if (current is! DeviceNumberEntry || current.busy || check == null) return;
    final flow = _flow;
    emit(DeviceNumberEntry(current.request, tries: current.tries, busy: true));
    try {
      final right = await check(typed);
      if (isClosed || (flow?.isCancelled ?? false)) return;
      emit(
        right
            ? const DeviceEnd(
                title: 'Готово',
                text:
                    'Новое устройство получило ключ. Зашифрованные чаты '
                    'откроются на нём через несколько секунд.',
              )
            : DeviceNumberEntry(current.request, tries: current.tries + 1),
      );
    } catch (error) {
      if (!isClosed && !(flow?.isCancelled ?? false)) _fail(error);
    }
  }

  Future<void> _decline(ChatDeviceRequest request, DeviceRequestState next) {
    _flow?.cancel();
    emit(next);
    return _repository.declineDevice(request.id).then((_) => look());
  }

  Future<void> reject() async {
    final current = state;
    if (current is! DeviceAsk) return;
    await _decline(
      current.request,
      const DeviceEnd(
        title: 'Запрос отклонён',
        text:
            'Доступ не выдан. Если вы сейчас не входили на другом устройстве, '
            'сообщите администратору: возможно, кто-то вошёл под вашим именем.',
      ),
    );
  }

  Future<void> cancel() async {
    final request = switch (state) {
      DeviceWaiting(:final request) => request,
      DeviceNumberEntry(:final request) => request,
      _ => null,
    };
    if (request != null) await _decline(request, const DeviceIdle());
  }

  Future<void> finish() {
    emit(const DeviceIdle());
    return look();
  }

  void reset() {
    _flow?.cancel();
    if (!isClosed) emit(const DeviceIdle());
  }

  @override
  Future<void> close() async {
    _flow?.cancel();
    await _sub.cancel();
    await super.close();
  }
}
