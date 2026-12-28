import 'dart:async';
import 'dart:collection';
import 'dart:isolate';

typedef CryptoRunner = Future<R> Function<A, R>(R Function(A) work, A input);

Future<R> _spawn<A, R>(R Function(A) work, A input) =>
    Isolate.run(() => work(input));

CryptoRunner isolateRunner({int parallel = 3}) {
  var active = 0;
  final waiting = Queue<Completer<void>>();
  return <A, R>(work, input) async {
    if (active >= parallel) {
      final turn = Completer<void>();
      waiting.add(turn);
      await turn.future;
    } else {
      active++;
    }
    try {
      return await _spawn(work, input);
    } finally {
      if (waiting.isEmpty) {
        active--;
      } else {
        waiting.removeFirst().complete();
      }
    }
  };
}
