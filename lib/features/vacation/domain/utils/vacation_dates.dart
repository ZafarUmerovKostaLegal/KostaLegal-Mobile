import '../entities/vacation_models.dart';
import 'vacation_logic.dart';

typedef DateSpan = ({String from, String to});

String addDays(String ymd, int days) {
  final date = vacationParseYmd(ymd);
  return vacationYmd(DateTime(date.year, date.month, date.day + days));
}

bool isWeekendDay(String ymd) => isWeekendDate(vacationParseYmd(ymd));

Iterable<String> daysBetween(String from, String to) sync* {
  for (var day = from; day.compareTo(to) <= 0; day = addDays(day, 1)) {
    yield day;
  }
}

bool spansMeet(DateSpan a, DateSpan b) =>
    a.from.compareTo(b.to) <= 0 && a.to.compareTo(b.from) >= 0;

List<DateSpan> mergeSpans(Iterable<DateSpan> spans) {
  final sorted = spans.toList()..sort((a, b) => a.from.compareTo(b.from));
  final out = <DateSpan>[];
  for (final span in sorted) {
    final last = out.lastOrNull;
    if (last != null && span.from.compareTo(addDays(last.to, 1)) <= 0) {
      if (span.to.compareTo(last.to) > 0) {
        out.last = (from: last.from, to: span.to);
      }
    } else {
      out.add(span);
    }
  }
  return out;
}

String shortVacationRange(String from, String to) {
  final a = vacationParseYmd(from);
  final b = vacationParseYmd(to);
  final end = '${b.day} ${ruMonthsShort[b.month - 1]}';
  if (from == to) return end;
  return a.year == b.year && a.month == b.month
      ? '${a.day}–$end'
      : '${a.day} ${ruMonthsShort[a.month - 1]} – $end';
}

bool isBookedAnnual(LeaveRequest request) =>
    request.kind == 'annual_vacation' &&
    (isAwaitingDecision(request) || request.status == LeaveStatus.approved);
