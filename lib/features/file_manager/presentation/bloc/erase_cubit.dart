import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';
import '../../domain/files_admin_repository.dart';

typedef BinEntry = ({TrashItem item, bool archived});

int binSize(TrashItem item) => item.stored > 0 ? item.stored : item.size;

class EraseState extends Equatable {
  const EraseState({
    this.entries = const [],
    this.loading = true,
    this.busy = false,
    this.error,
  });

  final List<BinEntry> entries;
  final bool loading;
  final bool busy;
  final String? error;

  List<TrashItem> get erasable => [
    for (final entry in entries)
      if (entry.item.canPurge) entry.item,
  ];

  @override
  List<Object?> get props => [entries, loading, busy, error];
}

class EraseCubit extends Cubit<EraseState> {
  EraseCubit({
    required MattersRepository matters,
    required FilesAdminRepository admin,
  }) : _matters = matters,
       _admin = admin,
       super(const EraseState());

  final MattersRepository _matters;
  final FilesAdminRepository _admin;

  Future<List<TrashItem>> _archive() async {
    try {
      return await _matters.trash(archived: true);
    } catch (_) {
      return const [];
    }
  }

  Future<void> load() async {
    if (isClosed) return;
    emit(EraseState(entries: state.entries));
    try {
      final archived = _archive();
      final trash = await _matters.trash();
      final archive = await archived;
      if (isClosed) return;
      emit(
        EraseState(
          loading: false,
          entries: [
            for (final item in trash) (item: item, archived: false),
            for (final item in archive) (item: item, archived: true),
          ]..sort((a, b) => binSize(b.item).compareTo(binSize(a.item))),
        ),
      );
    } catch (e) {
      if (isClosed) return;
      emit(
        EraseState(
          entries: state.entries,
          loading: false,
          error: userErrorText(e),
        ),
      );
    }
  }

  Future<String?> restore(TrashItem item) async {
    try {
      await _matters.restoreTrash(item);
    } catch (e) {
      return userErrorText(e);
    }
    await load();
    return null;
  }

  Future<({int bytes, int failed})> erase(List<TrashItem> items) async {
    if (state.busy) return (bytes: 0, failed: 0);
    emit(EraseState(entries: state.entries, loading: false, busy: true));
    var bytes = 0;
    var failed = 0;
    for (final item in items) {
      try {
        bytes += await _admin.erase(item);
      } catch (_) {
        failed++;
      }
    }
    await load();
    return (bytes: bytes, failed: failed);
  }
}
