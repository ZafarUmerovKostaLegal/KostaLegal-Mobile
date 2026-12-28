import 'package:equatable/equatable.dart';

const firmFoundingYear = 2015;
const _month = DateTime.august;
const _day = 19;

class FirmPostcard extends Equatable {
  const FirmPostcard({required this.year, required this.years});

  final int year;
  final int years;

  String get coverTitle => '$years ${_yearsWord(years)}';
  String get coverBadge => '19 августа';
  String get insideEyebrow => '$years-я годовщина';
  String get insideTitle => 'Уважаемые партнёры, коллеги!';

  List<String> get paragraphs => [
    'От всей команды Kosta Legal искренне поздравляем вас с $years-й '
        'годовщиной нашей фирмы! 🎉',
    'В этот особенный день хотим поблагодарить вас за лидерство, поддержку, '
        'внимание и веру в каждого из нас. Ваше умение вдохновлять и '
        'направлять помогает нам развиваться, раскрывать свой потенциал и '
        'вместе достигать новых высот. 🙏',
    'Мы гордимся тем, что являемся частью Kosta Legal, и ценим каждый наш '
        'общий успех. Желаем фирме дальнейшего роста, новых побед, ярких '
        'проектов и процветания! ❤️',
    'Пусть этот день станет праздником нашей команды, нашего единства и '
        'всего того, что мы создаём вместе. 😊',
    'С уважением, благодарностью и самыми тёплыми пожеланиями, вся команда '
        'Kosta Legal ❤️',
  ];

  @override
  List<Object?> get props => [year, years];
}

String _yearsWord(int n) {
  final tens = n % 100;
  if (tens >= 11 && tens <= 14) return 'лет';
  return switch (n % 10) {
    1 => 'год',
    2 || 3 || 4 => 'года',
    _ => 'лет',
  };
}

FirmPostcard? firmPostcardFor(DateTime now) {
  if (now.month != _month || now.day != _day) return null;
  final years = now.year - firmFoundingYear;
  return FirmPostcard(year: now.year, years: years < 1 ? 1 : years);
}

abstract interface class PostcardSeenRepository {
  int? seenYear(String email);
  Future<void> markSeen(String email, int year);
}
