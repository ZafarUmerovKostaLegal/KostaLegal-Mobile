import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_confirmations_parser.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_review_event.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_review_history.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_report_ui.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/tt_review_history_sheet.dart';

import 'tt_reports_test_support.dart';

final _start = DateTime.utc(2026, 12, 14, 9);

TtReviewEvent _event(
  TtReviewEventKind kind,
  Duration after, {
  String from = '',
  String to = '',
  int actor = 1,
  bool legacy = false,
}) => TtReviewEvent(
  id: '${kind.name}$after',
  kind: kind,
  at: _start.add(after),
  from: from,
  to: to,
  actorId: actor,
  legacy: legacy,
);

final _submitted = _event(TtReviewEventKind.submitted, Duration.zero);
final _confirmed = _event(
  TtReviewEventKind.confirmed,
  const Duration(days: 1, hours: 2, minutes: 5),
  actor: 0,
);

void main() {
  test('durations hide minutes once a day has passed', () {
    String label(Duration d) => ttDurationLabel(_start, _start.add(d));
    expect(label(Duration.zero), '0 мин');
    expect(label(const Duration(hours: 2)), '2 ч');
    expect(label(const Duration(hours: 2, minutes: 5)), '2 ч 5 мин');
    expect(label(const Duration(days: 1, minutes: 5)), '1 дн.');
    expect(label(const Duration(minutes: -5)), '0 мин');
  });

  test('a reopened report is waiting again', () {
    final now = _start.add(const Duration(days: 3));
    expect(ttReviewSummary([], now), isNull);
    expect(
      ttReviewSummary([_submitted, _confirmed], now),
      'Проверка заняла 1 дн. 2 ч',
    );
    expect(
      ttReviewSummary([
        _submitted,
        _confirmed,
        _event(TtReviewEventKind.reopened, const Duration(days: 2)),
      ], now),
      'На проверке уже 3 дн.',
    );
  });

  test('event texts name people and priorities', () {
    String text(TtReviewEventKind kind, {String from = '', String to = ''}) =>
        ttReviewEventText(
          _event(kind, Duration.zero, from: from, to: to),
          (id) => 'Партнёр $id',
        );
    expect(
      text(TtReviewEventKind.priority, from: 'yellow', to: 'red'),
      'Приоритет: не срочно → срочно',
    );
    expect(text(TtReviewEventKind.signed, to: '3'), 'Подпись: Партнёр 3');
  });

  test('parser skips unknown rows', () {
    final events = parseTtReviewEvents(
      '[{"id":"1","kind":"signed","to":"3","actorAuthUserId":3,'
      '"at":"2026-12-14T09:00:00+00:00","legacy":true},'
      '{"id":"2","kind":"other","at":"2026-12-14T09:00:00Z"},'
      '{"id":"3","kind":"signed","at":""}]',
    );
    expect(events.single.kind, TtReviewEventKind.signed);
    expect(events.single.to, '3');
    expect(events.single.legacy, isTrue);
  });

  test('archive groups months from new to old', () {
    final months = ttArchiveByMonth([
      confirmation('old', to: '2025-12-31'),
      confirmation('b', name: 'Бета', to: '2026-02-28'),
      confirmation('a', name: 'Альфа', to: '2026-02-28'),
      confirmation('mid', to: '2026-02-15'),
      confirmation('broken', to: ''),
    ]);
    expect(months.map((m) => m.key), ['2026-02', '2025-12']);
    expect(months.first.items.map((i) => i.id), ['a', 'b', 'mid']);
  });

  testWidgets('sheet shows the timeline and retries after an error', (
    tester,
  ) async {
    final reports = FakeReports()
      ..actionError = const ServerException('Нет связи');
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTtReviewHistory(
              context,
              item: confirmation('a'),
              reports: reports,
              people: TtPeople({for (final u in reportUsers) u.id: u}),
              now: () => _start.add(const Duration(days: 5)),
            ),
            child: const Text('открыть'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('открыть'));
    await tester.pumpAndSettle();
    expect(find.text('Нет связи'), findsOneWidget);

    reports
      ..actionError = null
      ..history = [_submitted, _confirmed];
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Проверка заняла 1 дн. 2 ч'), findsOneWidget);
    expect(find.text('Подтверждён всеми партнёрами'), findsOneWidget);
    expect(find.textContaining('автоматически'), findsOneWidget);
    expect(find.textContaining('через 1 дн. 2 ч'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
