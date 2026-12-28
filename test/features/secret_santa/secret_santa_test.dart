import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/secret_santa/data/santa_repository_impl.dart';
import 'package:kosta_legal/features/secret_santa/domain/santa_models.dart';
import 'package:kosta_legal/features/secret_santa/presentation/santa_cubits.dart';
import 'package:kosta_legal/features/secret_santa/presentation/santa_sheet.dart';

const _people = [
  SantaPerson(id: 1, name: 'Анна Ли', position: 'Юрист'),
  SantaPerson(id: 2, name: 'Борис Ким'),
  SantaPerson(id: 3, name: 'Вера Цой'),
  SantaPerson(id: 4, name: 'Глеб Пак'),
];

class _Santa implements SantaRepository {
  SantaMine me = const SantaMine();
  SantaAdmin state = const SantaAdmin();
  final List<SantaDraft> saved = [];
  bool failReveal = false;

  @override
  bool nameHidden = false;

  @override
  Future<void> setNameHidden(bool hidden) async => nameHidden = hidden;

  @override
  Future<SantaMine> mine() async => me;

  @override
  Future<String> reveal() async {
    if (failReveal) throw const ServerException('Вы не участвуете');
    return 'Вера Цой';
  }

  @override
  Future<SantaAdmin> admin() async => state;

  @override
  Future<SantaAdmin> save(SantaDraft draft) async {
    saved.add(draft);
    return state = SantaAdmin(
      game: SantaGame(
        title: draft.title,
        budget: draft.budget,
        exchangeOn: draft.exchangeOn,
        drawn: state.game?.drawn ?? false,
      ),
      participants: draft.participants,
    );
  }

  SantaAdmin _drawn(bool drawn) => state = SantaAdmin(
    game: SantaGame(title: state.game!.title, drawn: drawn),
    participants: state.participants,
  );

  @override
  Future<SantaAdmin> draw() async => _drawn(true);

  @override
  Future<SantaAdmin> reset() async => _drawn(false);

  @override
  Future<List<SantaPerson>> people() async => _people;
}

Widget _app(SantaRepository repository) => MaterialApp(
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => showSecretSanta(context, repository),
        child: const Text('open'),
      ),
    ),
  ),
);

const _both = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  test('parses the game exactly as the server sends it', () {
    final mine = parseSantaMine(
      jsonDecode(
            '{"game":{"title":"Санта 2026","budget":"300 000",'
            '"exchangeOn":"2026-12-30","status":"drawn"},"isAdmin":true,'
            '"participant":true,"revealed":true,"receiver":"Вера Цой",'
            '"participantCount":4}',
          )
          as Map<String, Object?>,
    );
    expect(mine.game!.drawn, isTrue);
    expect(mine.game!.exchangeOn, DateTime(2026, 12, 30));
    expect(mine.receiver, 'Вера Цой');
    expect(mine.count, 4);
    expect(parseSantaMine({'game': null}).game, isNull);
    final admin = parseSantaAdmin({
      'game': null,
      'participants': [
        {'userId': 3, 'name': 'Вера'},
        {'userId': 'x'},
      ],
      'revealedCount': 1,
    });
    expect(admin.participants.single.id, 3);
    expect(admin.revealed, 1);
  });

  test('budget, days, countdown and shuffle rules', () {
    expect(santaBudgetText('300000'), '300 000');
    expect(santaBudgetText('300 000 сум'), '300 000 сум');
    expect(santaDaysWord(1), 'день');
    expect(santaDaysWord(3), 'дня');
    expect(santaDaysWord(12), 'дней');
    expect(santaInitials('Вера  Цой'), 'ВЦ');
    expect(santaInitials(' '), '?');
    final left = santaTimeLeft(
      DateTime(2026, 12, 30),
      DateTime(2026, 12, 28, 22, 58, 57),
    );
    expect(left, (days: 1, hours: 1, minutes: 1, seconds: 3));
    expect(santaTimeLeft(DateTime(2026), DateTime(2026)), isNull);
    final total = santaShuffleSteps().fold(
      Duration.zero,
      (sum, step) => sum + step,
    );
    expect(total, const Duration(milliseconds: 6200));
    expect(santaDecoyName(Random(1)).split(' '), hasLength(2));
  });

  test('after the draw players can be added but not removed', () async {
    final repository = _Santa()
      ..state = SantaAdmin(
        game: const SantaGame(title: 'Игра', drawn: true),
        participants: _people.take(3).toList(),
        revealed: 1,
      );
    var changes = 0;
    final cubit = SantaAdminCubit(repository, onChanged: () => changes++);
    await cubit.load();
    cubit.toggle(_people.first);
    expect(cubit.state.picked, {1, 2, 3});
    cubit.toggle(_people.last);
    expect(cubit.state.added, 1);
    await cubit.save();
    expect(repository.saved.single.participants, hasLength(4));
    expect(cubit.state.message, 'Игроки добавлены');
    expect(changes, 1);
    await cubit.reset();
    expect(cubit.state.drawn, isFalse);
    await cubit.close();
  });

  testWidgets('the giftee is revealed after the shuffle', (tester) async {
    final repository = _Santa()
      ..nameHidden = true
      ..me = const SantaMine(
        game: SantaGame(title: 'Санта 2026', budget: '300 000', drawn: true),
        participant: true,
        count: 4,
      );
    await tester.pumpWidget(_app(repository));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Санта 2026'), findsOneWidget);
    expect(find.text('Настройки'), findsNothing);
    await tester.tap(find.textContaining('Узнать подопечного'));
    await tester.pump();
    expect(find.text('Вера Цой'), findsNothing);
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Вера Цой'), findsOneWidget);
    expect(repository.nameHidden, isFalse);
    await tester.tap(find.bySemanticsLabel('Показывать имя'));
    await tester.pumpAndSettle();
    expect(find.text('Вера Цой'), findsNothing);
    expect(repository.nameHidden, isTrue);
    expect(tester.takeException(), isNull);
  }, variant: _both);

  testWidgets('an error stops the shuffle', (tester) async {
    final repository = _Santa()
      ..failReveal = true
      ..me = const SantaMine(game: SantaGame(drawn: true), participant: true);
    await tester.pumpWidget(_app(repository));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Узнать подопечного'));
    await tester.pumpAndSettle();
    expect(find.text('Вы не участвуете'), findsOneWidget);
    expect(find.textContaining('Узнать подопечного'), findsOneWidget);
  });

  testWidgets('the administrator picks people and draws', (tester) async {
    tester.view.physicalSize = const Size(420, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _Santa()..me = const SantaMine(isAdmin: true);
    await tester.pumpWidget(_app(repository));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Игра ещё не создана.'), findsOneWidget);
    await tester.tap(find.text('Настройки'));
    await tester.pumpAndSettle();
    expect(find.text('Нужно минимум 3 участника'), findsOneWidget);
    await tester.tap(find.text('Выбрать найденных'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Борис Ким'));
    await tester.pumpAndSettle();
    expect(find.text('Участники: 3'), findsOneWidget);
    await tester.tap(find.text('Провести жеребьёвку'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Провести'));
    await tester.pumpAndSettle();
    expect(
      [for (final p in repository.saved.single.participants) p.id],
      [1, 3, 4],
    );
    expect(find.text('Сбросить жеребьёвку'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: _both);
}
