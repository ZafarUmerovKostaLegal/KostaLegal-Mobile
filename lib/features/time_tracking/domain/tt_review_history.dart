import 'entities/tt_partner_confirmation.dart';
import 'entities/tt_report_models.dart';
import 'entities/tt_review_event.dart';

String ttDurationLabel(DateTime from, DateTime to) {
  final seconds = to.difference(from).inSeconds;
  final minutes = seconds <= 0 ? 0 : (seconds / 60).round();
  final days = minutes ~/ 1440;
  final hours = minutes % 1440 ~/ 60;
  final rest = minutes % 60;
  return [
    if (days > 0) '$days дн.',
    if (hours > 0) '$hours ч',
    if (days == 0 && (rest > 0 || hours == 0)) '$rest мин',
  ].join(' ');
}

String ttReviewEventText(TtReviewEvent event, String Function(int id) name) {
  String priority(String raw) =>
      TtReviewPriority.values.any((p) => p.apiValue == raw)
      ? TtReviewPriority.parse(raw).label.toLowerCase()
      : raw;
  String partner() => switch (int.tryParse(event.to)) {
    final id? => name(id),
    null => 'партнёр',
  };
  return switch (event.kind) {
    TtReviewEventKind.submitted => 'Отправлен на проверку',
    TtReviewEventKind.resubmitted => 'Отправлен на проверку повторно',
    TtReviewEventKind.priority =>
      'Приоритет: ${priority(event.from)} → ${priority(event.to)}',
    TtReviewEventKind.signed => 'Подпись: ${partner()}',
    TtReviewEventKind.unsigned => 'Подпись отозвана: ${partner()}',
    TtReviewEventKind.confirmed => 'Подтверждён всеми партнёрами',
    TtReviewEventKind.reopened => 'Снова ждёт подписей',
    TtReviewEventKind.reset => 'Подписи сброшены: в отчёте изменили записи',
  };
}

String? ttReviewSummary(List<TtReviewEvent> events, DateTime now) {
  DateTime? submitted;
  for (final event in events) {
    if (event.kind == TtReviewEventKind.submitted) {
      submitted = event.at;
      break;
    }
  }
  if (submitted == null) return null;
  for (final event in events.reversed) {
    switch (event.kind) {
      case TtReviewEventKind.confirmed:
        return 'Проверка заняла ${ttDurationLabel(submitted, event.at)}';
      case TtReviewEventKind.reopened ||
          TtReviewEventKind.reset ||
          TtReviewEventKind.unsigned ||
          TtReviewEventKind.resubmitted:
        return 'На проверке уже ${ttDurationLabel(submitted, now)}';
      default:
        continue;
    }
  }
  return 'На проверке уже ${ttDurationLabel(submitted, now)}';
}

class TtArchiveMonth {
  const TtArchiveMonth({
    required this.year,
    required this.month,
    required this.items,
  });

  final int year;
  final int month;
  final List<TtPartnerConfirmation> items;

  String get key => '$year-${month.toString().padLeft(2, '0')}';
}

List<TtArchiveMonth> ttArchiveByMonth(List<TtPartnerConfirmation> items) {
  final months = <String, List<TtPartnerConfirmation>>{};
  for (final item in items) {
    final date = DateTime.tryParse(item.dateTo);
    if (date == null) continue;
    (months['${date.year}-${date.month.toString().padLeft(2, '0')}'] ??= [])
        .add(item);
  }
  final keys = months.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final key in keys)
      TtArchiveMonth(
        year: int.parse(key.split('-').first),
        month: int.parse(key.split('-').last),
        items: months[key]!
          ..sort((a, b) {
            final order = b.dateTo.compareTo(a.dateTo);
            return order != 0
                ? order
                : a.displayTitle.toLowerCase().compareTo(
                    b.displayTitle.toLowerCase(),
                  );
          }),
      ),
  ];
}
