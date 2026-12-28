import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/files_admin_repository.dart';

const monitoringLocked = 423;

class MonitoringState extends Equatable {
  const MonitoringState({
    this.unlocked = false,
    this.stats,
    this.busy = false,
    this.rebuilding = false,
    this.updatedAt,
    this.error,
  });

  final bool unlocked;
  final FilesStats? stats;
  final bool busy;
  final bool rebuilding;
  final DateTime? updatedAt;
  final String? error;

  @override
  List<Object?> get props => [
    unlocked,
    stats,
    busy,
    rebuilding,
    updatedAt,
    error,
  ];
}

class MonitoringCubit extends Cubit<MonitoringState> {
  MonitoringCubit({
    required FilesAdminRepository repository,
    DateTime Function() now = DateTime.now,
  }) : _repository = repository,
       _now = now,
       super(const MonitoringState());

  static const _expired =
      'Сессия мониторинга истекла или пароль сменили. Введите пароль ещё раз.';

  final FilesAdminRepository _repository;
  final DateTime Function() _now;
  MonitoringPass? _pass;

  Future<void> unlock(String password) async {
    if (state.busy || password.isEmpty) return;
    emit(const MonitoringState(busy: true));
    try {
      final pass = await _repository.unlock(password);
      if (isClosed) return;
      _pass = pass;
      emit(const MonitoringState(unlocked: true));
    } catch (e) {
      if (!isClosed) emit(MonitoringState(error: userErrorText(e)));
      return;
    }
    await load();
  }

  void lock([String? error]) {
    _pass = null;
    if (!isClosed) emit(MonitoringState(error: error));
  }

  String? _token() {
    final pass = _pass;
    if (pass == null) return null;
    final expires = pass.expiresAt;
    if (expires != null && !expires.isAfter(_now())) {
      lock(_expired);
      return null;
    }
    return pass.token;
  }

  bool _lost(Object error) {
    if (error is! ServerException || error.statusCode != monitoringLocked) {
      return false;
    }
    lock(_expired);
    return true;
  }

  Future<void> load() async {
    final token = _token();
    if (token == null || isClosed) return;
    emit(
      MonitoringState(
        unlocked: true,
        stats: state.stats,
        updatedAt: state.updatedAt,
        busy: true,
      ),
    );
    try {
      final stats = await _repository.stats(token);
      if (isClosed || _pass?.token != token) return;
      emit(MonitoringState(unlocked: true, stats: stats, updatedAt: _now()));
    } catch (e) {
      if (isClosed || _pass?.token != token || _lost(e)) return;
      emit(
        MonitoringState(
          unlocked: true,
          stats: state.stats,
          updatedAt: state.updatedAt,
          error: userErrorText(e),
        ),
      );
    }
  }

  Future<String?> rebuild() async {
    final token = _token();
    if (token == null || state.rebuilding || state.busy) return null;
    emit(
      MonitoringState(
        unlocked: true,
        stats: state.stats,
        updatedAt: state.updatedAt,
        rebuilding: true,
      ),
    );
    String? error;
    try {
      await _repository.rebuildTree(token);
    } catch (e) {
      if (isClosed || _lost(e)) return null;
      error = userErrorText(e);
    }
    if (isClosed || _pass?.token != token) return error;
    emit(
      MonitoringState(
        unlocked: true,
        stats: state.stats,
        updatedAt: state.updatedAt,
      ),
    );
    if (error == null) await load();
    return error;
  }
}
