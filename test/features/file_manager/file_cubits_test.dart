import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/file_manager/domain/file_logic.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/disk_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/doc_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/doc_search_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/files_load_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/matter_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/uploads_cubit.dart';

import 'file_test_support.dart';

const _file = (path: '/a.pdf', name: 'a.pdf', size: 100);
const _other = (path: '/b.pdf', name: 'b.pdf', size: 300);

void main() {
  group('disk', () {
    late FakeDisk disk;
    late DiskCubit cubit;

    setUp(() {
      disk = FakeDisk();
      cubit = DiskCubit(repository: disk, delay: Duration.zero);
    });
    tearDown(() => cubit.close());

    test('opens folders and goes up', () async {
      await cubit.refresh();
      expect(cubit.state.items.map((item) => item.id), [
        'f1',
        'f2',
        'd2',
        'd1',
      ]);
      await cubit.open('f1');
      expect(cubit.state.view.title, 'Договоры');
      await cubit.up();
      expect(cubit.state.view.folderId, isNull);
    });

    test('searches inside the current folder', () async {
      await cubit.open('f1');
      cubit.search('аренда');
      expect(cubit.state.loading, isTrue);
      await pumpEventQueue();
      expect(disk.calls.last, 'search аренда f1');
      expect(cubit.state.items.single.id, 'd3');
      cubit.search('');
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.items, hasLength(1));
    });

    test('an old answer does not replace a new folder', () async {
      final gate = disk.gate = Completer();
      final first = cubit.refresh();
      disk.gate = null;
      await cubit.open('f1');
      gate.complete();
      await first;
      expect(cubit.state.view.folderId, 'f1');
    });

    test('the selection is cleared after an action', () async {
      await cubit.refresh();
      cubit.toggle(cubit.state.items.first);
      cubit.selectAll();
      expect(cubit.state.chosen, hasLength(4));
      disk.error = 'Нет прав';
      expect(
        await cubit.run(() => disk.remove(cubit.state.chosen)),
        'Нет прав',
      );
      expect(cubit.state.selected, hasLength(4));
      disk.error = null;
      expect(await cubit.run(() => disk.remove(cubit.state.chosen)), isNull);
      expect(cubit.state.selected, isEmpty);
      expect(disk.calls.last, 'browse null false');
    });

    test('the second tap reverses the order', () async {
      await cubit.refresh();
      cubit.order(FileSort.size);
      expect(cubit.state.descending, isTrue);
      cubit.order(FileSort.size);
      expect(cubit.state.descending, isFalse);
    });

    test('an error keeps the shown folder', () async {
      await cubit.refresh();
      disk.error = 'Сбой';
      await cubit.refresh();
      expect(cubit.state.error, 'Сбой');
      expect(cubit.state.items, hasLength(4));
    });
  });

  group('matter', () {
    test('shows only children of the open folder', () async {
      final matters = FakeMatters();
      final cubit = MatterCubit(repository: matters, matterId: 'm1');
      addTearDown(cubit.close);
      await cubit.refresh();
      expect(cubit.state.folders.map((folder) => folder.id), ['a']);
      cubit.search('KL-000001');
      expect(cubit.state.folders, isEmpty);
      expect(cubit.state.documents, hasLength(1));
      await cubit.open('a');
      expect(cubit.state.query, isEmpty);
      expect(cubit.state.folders.map((folder) => folder.id), ['b']);
      await cubit.up();
      expect(matters.calls.last, 'browse m1 null');
    });
  });

  group('documents', () {
    test('search waits for a query or a type', () async {
      final matters = FakeMatters();
      final cubit = DocSearchCubit(repository: matters, delay: Duration.zero);
      addTearDown(cubit.close);
      cubit.search(' ');
      await pumpEventQueue();
      expect(matters.calls, isEmpty);
      cubit.search('иск');
      await pumpEventQueue();
      expect(cubit.state.result!.total, 1);
      cubit.filter(FileKind.pdf);
      await pumpEventQueue();
      expect(matters.calls.last, 'search иск pdf');
      cubit
        ..filter(null)
        ..search('');
      expect(cubit.state.result, isNull);
    });

    DocCubit card(FakeMatters matters, FakeUploads uploads) {
      final cubit = DocCubit(
        repository: matters,
        uploads: uploads,
        doc: testDoc('1'),
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('a card remembers changes', () async {
      final matters = FakeMatters();
      final cubit = card(matters, FakeUploads());
      await cubit.load();
      expect(cubit.changed, isFalse);
      expect(await cubit.favorite(), isNull);
      expect((cubit.state.favorite, cubit.changed), (true, true));
      matters.error = 'Занят';
      expect(await cubit.favorite(), 'Занят');
      expect(cubit.state.favorite, isTrue);
      expect(cubit.state.busy, isNull);
    });

    test('a large version goes in parts', () async {
      final matters = FakeMatters();
      final uploads = FakeUploads();
      final cubit = card(matters, uploads);
      await cubit.load();
      await cubit.checkin(file: _file, comment: 'Правки');
      expect(matters.calls, contains('checkin 1 a.pdf "Правки"'));
      expect(uploads.calls, isEmpty);
      await cubit.checkin(
        file: (path: '/v.pdf', name: 'v.pdf', size: fileMemoryLimit + 1),
      );
      expect(uploads.calls, ['v.pdf m1 null 1 false']);
      expect(matters.calls, contains('checkin 1 null ""'));
    });
  });

  group('lists', () {
    test('an action error does not reload', () async {
      var loads = 0;
      final cubit = FilesLoadCubit<int>(() async => ++loads);
      addTearDown(cubit.close);
      await cubit.load();
      expect(
        await cubit.run(() async => throw const ServerException('Нет')),
        'Нет',
      );
      expect(cubit.state.data, 1);
      expect(await cubit.run(() async {}), isNull);
      expect(cubit.state.data, 2);
    });
  });

  group('uploads', () {
    late FakeUploads uploads;
    late UploadsCubit cubit;

    setUp(() {
      uploads = FakeUploads();
      cubit = UploadsCubit(uploads: uploads);
    });
    tearDown(() => cubit.close());

    UploadStatus status(int index) => cubit.state.items[index].status;

    test('files go one by one', () async {
      final gate = uploads.gate = Completer<UploadResult>();
      cubit.add(const [_file, _other], const UploadTarget(), place: 'Диск');
      await pumpEventQueue();
      expect(uploads.calls, hasLength(1));
      uploads.progress!(50);
      expect(cubit.state.progress, 50 / 400);
      uploads.gate = null;
      final before = cubit.state;
      gate.complete((outcome: UploadOutcome.created, name: 'a.pdf'));
      await pumpEventQueue();
      expect([status(0), status(1)], [UploadStatus.done, UploadStatus.done]);
      expect(cubit.state.finishedSince(before, (_) => true), isTrue);
      expect(cubit.state.finishedSince(before, (_) => false), isFalse);
      expect(cubit.state.finishedSince(cubit.state, (_) => true), isFalse);
    });

    test('a duplicate is uploaded only after a confirmation', () async {
      uploads.outcome = UploadOutcome.duplicate;
      cubit.add(
        const [_file],
        const UploadTarget(matterId: 'm'),
        place: 'Дело',
      );
      await pumpEventQueue();
      expect(status(0), UploadStatus.duplicate);
      cubit.retry(0);
      await pumpEventQueue();
      expect(status(0), UploadStatus.done);
      expect(uploads.calls.last, 'a.pdf m null null true');
    });

    test('a failed upload continues in the same session', () async {
      uploads.error = const NetworkException();
      cubit.add(const [_file], const UploadTarget(), place: 'Диск');
      await pumpEventQueue();
      expect(status(0), UploadStatus.failed);
      uploads.error = null;
      cubit.retry(0);
      await pumpEventQueue();
      expect(status(0), UploadStatus.done);
      expect(uploads.sessions.first, same(uploads.sessions.last));
    });

    test('a canceled upload frees the queue', () async {
      final gate = uploads.gate = Completer<UploadResult>();
      cubit.add(const [_file, _other], const UploadTarget(), place: 'Диск');
      await pumpEventQueue();
      uploads.sessions.single.remoteId = 'u';
      await cubit.cancel(0);
      expect(uploads.discarded, ['u']);
      uploads.gate = null;
      gate.completeError(const UploadCanceled());
      await pumpEventQueue();
      expect(
        [status(0), status(1)],
        [UploadStatus.canceled, UploadStatus.done],
      );
      cubit.clear();
      expect(cubit.state.items, isEmpty);
    });

    test('another account does not see the queue', () async {
      cubit
        ..attach(1)
        ..add(const [_file], const UploadTarget(), place: 'Диск');
      await pumpEventQueue();
      cubit.attach(1);
      expect(cubit.state.items, hasLength(1));
      cubit.attach(2);
      expect(cubit.state.items, isEmpty);
    });
  });
}
