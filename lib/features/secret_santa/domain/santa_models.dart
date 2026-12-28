import 'dart:math';

import 'package:equatable/equatable.dart';

const santaMinPeople = 3;
const santaTitleLimit = 200;
const santaBudgetLimit = 120;

class SantaGame extends Equatable {
  const SantaGame({
    this.title = '',
    this.budget = '',
    this.exchangeOn,
    this.drawn = false,
  });

  final String title;
  final String budget;
  final DateTime? exchangeOn;
  final bool drawn;

  @override
  List<Object?> get props => [title, budget, exchangeOn, drawn];
}

class SantaMine extends Equatable {
  const SantaMine({
    this.game,
    this.isAdmin = false,
    this.participant = false,
    this.receiver,
    this.count = 0,
  });

  final SantaGame? game;
  final bool isAdmin;
  final bool participant;
  final String? receiver;
  final int count;

  @override
  List<Object?> get props => [game, isAdmin, participant, receiver, count];
}

class SantaPerson extends Equatable {
  const SantaPerson({required this.id, required this.name, this.position = ''});

  final int id;
  final String name;
  final String position;

  @override
  List<Object?> get props => [id, name, position];
}

class SantaAdmin extends Equatable {
  const SantaAdmin({
    this.game,
    this.participants = const [],
    this.revealed = 0,
  });

  final SantaGame? game;
  final List<SantaPerson> participants;
  final int revealed;

  @override
  List<Object?> get props => [game, participants, revealed];
}

class SantaDraft extends Equatable {
  const SantaDraft({
    this.title = 'Тайный Санта',
    this.budget = '',
    this.exchangeOn,
    this.participants = const [],
  });

  final String title;
  final String budget;
  final DateTime? exchangeOn;
  final List<SantaPerson> participants;

  @override
  List<Object?> get props => [title, budget, exchangeOn, participants];
}

abstract interface class SantaRepository {
  Future<SantaMine> mine();
  Future<String> reveal();
  Future<SantaAdmin> admin();
  Future<SantaAdmin> save(SantaDraft draft);
  Future<SantaAdmin> draw();
  Future<SantaAdmin> reset();
  Future<List<SantaPerson>> people();

  bool get nameHidden;
  Future<void> setNameHidden(bool hidden);
}

const _syllables = [
  'ка',
  'ли',
  'на',
  'ро',
  'ми',
  'та',
  'са',
  'ве',
  'ди',
  'ла',
  'ру',
  'зо',
  'ни',
  'ма',
  'ра',
  'фа',
  'ко',
  'ле',
];

String santaDecoyName(Random random) {
  String word(int least) {
    final parts = least + random.nextInt(2);
    final text = [
      for (var i = 0; i < parts; i++)
        _syllables[random.nextInt(_syllables.length)],
    ].join();
    return text[0].toUpperCase() + text.substring(1);
  }

  return '${word(2)} ${word(3)}';
}

List<Duration> santaShuffleSteps({bool calm = false}) {
  final total = calm ? 1200 : 6200;
  final steps = <Duration>[];
  var elapsed = 0;
  var delay = 70.0;
  while (elapsed + delay < total) {
    steps.add(Duration(milliseconds: delay.round()));
    elapsed += delay.round();
    delay = min(520, delay * 1.11);
  }
  return steps..add(Duration(milliseconds: total - elapsed));
}

String santaInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final text = parts.take(2).map((p) => p[0].toUpperCase()).join();
  return text.isEmpty ? '?' : text;
}

String santaBudgetText(String value) {
  if (!RegExp(r'^[\d\s]*$').hasMatch(value)) return value;
  return value
      .replaceAll(RegExp(r'\D'), '')
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');
}

String santaDaysWord(int days) {
  final tens = days % 100;
  if (tens >= 11 && tens <= 14) return 'дней';
  return switch (days % 10) {
    1 => 'день',
    2 || 3 || 4 => 'дня',
    _ => 'дней',
  };
}

({int days, int hours, int minutes, int seconds})? santaTimeLeft(
  DateTime exchangeOn,
  DateTime now,
) {
  final left = exchangeOn.difference(now);
  if (left <= Duration.zero) return null;
  return (
    days: left.inDays,
    hours: left.inHours % 24,
    minutes: left.inMinutes % 60,
    seconds: left.inSeconds % 60,
  );
}
