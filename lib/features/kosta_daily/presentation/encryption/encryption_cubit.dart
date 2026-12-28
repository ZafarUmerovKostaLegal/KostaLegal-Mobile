import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/chat_encryption.dart';
import '../../domain/repositories/chat_encryption_repository.dart';

class EncryptionCubit extends Cubit<ChatEncryptionStatus?> {
  EncryptionCubit(this.repository) : super(null) {
    _sub = repository.changes.listen((_) => unawaited(refresh()));
    unawaited(refresh());
  }

  final ChatEncryptionRepository repository;
  late final StreamSubscription<void> _sub;

  Future<void> refresh() async {
    try {
      final status = await repository.status();
      if (!isClosed) emit(status);
    } catch (_) {
      return;
    }
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    await super.close();
  }
}
