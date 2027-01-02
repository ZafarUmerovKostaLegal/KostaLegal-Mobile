import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/usecases/time_tracking_usecases.dart';

import 'fake_time_tracking_repository.dart';

void main() {
  final startedAt = DateTime.utc(2024, 3, 2, 8);
  final timer = RunningTimer(
    draftOrEntryId: 'te_1',
    startedAt: startedAt,
    workDate: '2024-03-02',
  );
  late FakeTimeTrackingRepository repository;

  setUp(() => repository = FakeTimeTrackingRepository()..timer = timer);

  Future<bool> stop(Duration after) async {
    final result = await PersistTimerStop(repository)(
      PersistTimerStopParams(
        authUserId: 7,
        timer: timer,
        stoppedAt: startedAt.add(after),
      ),
    );
    return result.isRight();
  }

  test('a failed save keeps the stored timer for a retry', () async {
    repository.saveFailure = const NetworkFailure();
    expect(await stop(const Duration(hours: 1)), isFalse);
    expect(repository.timer, same(timer));

    repository.saveFailure = null;
    expect(await stop(const Duration(hours: 1)), isTrue);
    expect(repository.timer, isNull);
    expect(repository.entries.single.durationSeconds, 3600);
  });

  test('a timer shorter than a minute is dropped without a request', () async {
    expect(await stop(const Duration(seconds: 30)), isTrue);
    expect(repository.timer, isNull);
    expect(repository.creates, isEmpty);
  });
}
