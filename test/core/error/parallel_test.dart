import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/error/parallel.dart';

void main() {
  const failure = ServerException('Нет доступа', 403);

  Future<int> ok() async => 1;
  Future<int> broken() async => throw failure;

  test('the values come through', () async {
    expect(await unwrapParallel((ok(), ok()).wait), (1, 1));
  });

  test('the cause of a failure is kept', () async {
    await expectLater(
      unwrapParallel((ok(), broken()).wait),
      throwsA(same(failure)),
    );
    await expectLater(
      unwrapParallel((ok(), ok(), broken()).wait),
      throwsA(same(failure)),
    );
  });
}
