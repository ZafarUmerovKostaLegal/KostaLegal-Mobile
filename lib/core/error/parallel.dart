import 'dart:async';

typedef _Two = (AsyncError?, AsyncError?);
typedef _Three = (AsyncError?, AsyncError?, AsyncError?);

Future<T> unwrapParallel<T>(Future<T> joined) async {
  try {
    return await joined;
  } on ParallelWaitError<Object?, Object?> catch (error) {
    final first = switch (error.errors) {
      final _Two e => e.$1 ?? e.$2,
      final _Three e => e.$1 ?? e.$2 ?? e.$3,
      _ => null,
    };
    if (first == null) rethrow;
    Error.throwWithStackTrace(first.error, first.stackTrace);
  }
}
