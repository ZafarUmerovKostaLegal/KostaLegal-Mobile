import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/attendance/domain/entities/camera_data.dart';
import 'package:kosta_legal/features/attendance/domain/utils/camera_logic.dart';
import 'package:kosta_legal/features/attendance/presentation/bloc/camera_cubit.dart';

import 'attendance_env_support.dart';

void main() {
  test('camera data is managed by administrators, partners and IT', () {
    expect(canManageCameraData('Администратор'), isTrue);
    expect(canManageCameraData('Партнёр'), isTrue);
    expect(canManageCameraData('IT отдел'), isTrue);
    expect(canManageCameraData('Офис менеджер'), isFalse);
    expect(canManageCameraData(null), isFalse);
  });

  test('status, poll and import texts', () {
    final status = CameraStatus(
      total: 1234567,
      from: DateTime(2026, 1, 5),
      to: DateTime(2026, 2, 6),
      lastPoll: DateTime(2026, 2, 6, 9, 5),
    );
    expect(
      cameraStoredText(status),
      'В базе 1\u00A0234\u00A0567 отметок · 5 янв. 2026 — 6 февр. 2026',
    );
    expect(cameraStoredText(const CameraStatus()), 'В базе пока нет отметок');
    expect(cameraPollText(status), (CameraTone.ok, 'Камеры опрошены в 09:05'));
    expect(
      cameraPollText(const CameraStatus(polling: false)).$1,
      CameraTone.warning,
    );
    expect(cameraPollText(CameraStatus(pollError: 'x' * 200)), (
      CameraTone.error,
      'Ошибка опроса камер: ${'x' * 120}…',
    ));
    expect(cameraCsvProblem('a.xlsx', 5), 'Нужен файл .csv');
    expect(cameraCsvProblem('a.CSV', 0), contains('пустой'));
    expect(cameraCsvProblem('a.csv', cameraCsvLimit + 1), contains('40 МБ'));
    expect(cameraCsvProblem('a.csv', 5), isNull);
    expect(cameraImportText(const CameraImport()), contains('нет строк'));
    expect(
      cameraImportText(
        CameraImport(
          mapped: 2,
          from: DateTime(2026, 1, 1),
          to: DateTime(2026, 1, 2),
          unmapped: [for (var i = 0; i < 10; i++) 'P$i'],
        ),
      ),
      'Импортировано 2 отметки за 1 янв. 2026 — 2 янв. 2026. '
      'Не сопоставлены: P0, P1, P2, P3, P4, P5, P6, P7 и ещё 2',
    );
  });

  testWidgets('polls quickly while cameras load and reports the end', (
    tester,
  ) async {
    final repo = FakeCameras();
    final cubit = CameraCubit(repo);
    addTearDown(cubit.close);
    await cubit.resume();
    repo.value = const CameraStatus(total: 1, loading: true);
    await cubit.reload(dateFrom: '2026-01-01', dateTo: '2026-01-02');
    expect(repo.calls, ['status', 'reload:2026-01-01:2026-01-02']);
    await tester.pump(const Duration(seconds: 3));
    expect(cubit.state.reloading, isTrue);
    expect(cubit.state.message, isNull);

    await cubit.importCsv(path: 'x', name: 'x.csv', size: 1);
    expect(repo.calls, isNot(contains('import:x.csv')));

    repo.value = const CameraStatus(total: 9, loaded: 8, silentCameras: 1);
    await tester.pump(const Duration(seconds: 3));
    expect(cubit.state.busy, isFalse);
    expect(cubit.state.revision, 1);
    expect(
      cubit.state.message?.text,
      'Отметки с камер загружены: 8. Ошибок от камер: 1',
    );

    cubit.pause();
    final before = repo.calls.length;
    await tester.pump(const Duration(minutes: 5));
    expect(repo.calls, hasLength(before));
  });

  test('failed reload does not refresh the report', () async {
    final repo = FakeCameras()
      ..failWrite = const ServerException('Загрузка уже идёт');
    final cubit = CameraCubit(repo);
    addTearDown(cubit.close);
    await cubit.reload(dateFrom: 'a', dateTo: 'b');
    expect(cubit.state.message?.text, 'Загрузка уже идёт');
    expect(cubit.state.busy, isFalse);

    repo
      ..failWrite = null
      ..value = const CameraStatus(loadError: 'timeout');
    await cubit.reload(dateFrom: 'a', dateTo: 'b');
    await cubit.refresh();
    expect(cubit.state.revision, 0);
    expect(cubit.state.message?.text, 'Загрузка с камер не удалась: timeout');

    repo.failStatus = const NetworkException();
    await cubit.refresh();
    expect(cubit.state.failed, isTrue);
  });

  test('import checks the file and refreshes only when rows matched', () async {
    final repo = FakeCameras();
    final cubit = CameraCubit(repo);
    addTearDown(cubit.close);
    await cubit.importCsv(path: 'x', name: 'x.xlsx', size: 1);
    expect(repo.calls, isEmpty);
    await cubit.importCsv(path: 'x', name: 'x.csv', size: 1);
    expect(repo.calls, ['import:x.csv', 'status']);
    expect(cubit.state.revision, 1);
    repo.result = const CameraImport(unmapped: ['Bob']);
    await cubit.importCsv(path: 'x', name: 'x.csv', size: 1);
    expect(cubit.state.revision, 1);
    expect(cubit.state.message?.text, contains('Не сопоставлены: Bob'));
  });
}
