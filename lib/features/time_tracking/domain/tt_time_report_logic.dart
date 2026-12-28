import 'entities/tt_combined_invoice.dart';
import 'entities/tt_invoice.dart';
import 'entities/tt_time_report.dart';
import 'timesheet_description.dart';
import 'tt_combined_logic.dart';
import 'tt_invoice_logic.dart';
import 'tt_invoice_print.dart';
import 'tt_report_period.dart';

const _taskPairs = [
  ('Court Hearing Preparation', 'Подготовка к судебному заседанию'),
  ('Court Hearing', 'Судебное заседание'),
  ('Document Submission', 'Подача документов'),
  ('Document Review', 'Просмотр документов'),
  ('Drafting', 'Подготовка документов'),
  ('Drafting Documents', 'Подготовка документов'),
  ('Telephone calls', 'Телефонные звонки'),
  ('My mehnat registration', 'Регистрация My mehnat'),
  ('Kosta Legal Internal', 'Внутренние дела Kosta Legal'),
  ('Business Development', 'Развитие бизнеса'),
  ('Other research', 'Прочие исследования'),
  ('Review new legislation', 'Обзор нового законодательства'),
  ('Emails', 'Электронная переписка'),
  ('Meetings', 'Встречи'),
  ('Research', 'Исследования'),
  ('Accounting', 'Бухгалтерия'),
  ('Lunch/Dinner', 'Обед/ужин'),
  ('Proposals', 'Предложения'),
  ('Publications', 'Публикации'),
  ('Expense', 'Расход'),
  ('Manual', 'Вручную'),
  ('Other', 'Прочее'),
];

const _ranks = {
  'partner': 0,
  'counsel': 1,
  'senior associate': 2,
  'associate level ii': 3,
  'associate level i': 4,
  'associate': 5,
  'contracts manager': 6,
  'junior associate': 7,
  'trainee': 8,
};

const _dashes = {'', '—', '-', '–'};
const _genericFees = {'fixed fee', 'fixed amount', 'фиксированная сумма'};

final _spaces = RegExp(r'\s+');
final _notNumber = RegExp(r'[A-Za-z\s]');
final _generatedTitle = RegExp(
  '^(TIME REPORT FOR SERVICES PROVIDED IN |'
  'ОТЧЁТ О ВРЕМЕНИ ЗА УСЛУГИ, ОКАЗАННЫЕ В )',
  caseSensitive: false,
);

bool _blank(String text) => _dashes.contains(text.trim());

String localizeReportTask(String task, {required bool russian}) {
  final key = task.trim().toLowerCase();
  for (final (english, local) in _taskPairs) {
    if ((russian ? english : local).toLowerCase() == key) {
      return russian ? local : english;
    }
  }
  return task.trim();
}

String reportHours(double hours) {
  final [whole, part] = ttRoundMoney(hours).toStringAsFixed(2).split('.');
  return '${groupThousands(whole, '\u00A0')},$part';
}

double reportNumber(String raw) {
  var text = raw.trim().replaceAll(RegExp('[−–]'), '-');
  final negative = text.startsWith('-');
  text = text.replaceFirst('-', '').replaceAll(_notNumber, '');
  text = text.contains('.')
      ? text.replaceAll(',', '')
      : text.replaceAll(',', '.');
  final number = double.tryParse(text) ?? 0;
  return negative ? -number : number;
}

double _shown(double hours) => ttRoundMoney(hours);

double _hoursOf(Iterable<TimeReportRow> rows) => ttRoundMoney(
  rows.fold(0, (sum, row) => sum + _shown(reportNumber(row.hours))),
);

double _amountOf(Iterable<TimeReportRow> rows) =>
    ttRoundMoney(rows.fold(0, (sum, row) => sum + reportNumber(row.amount)));

String _dayText(String iso) {
  final date = ttParseIsoDate(iso);
  if (date == null) return '—';
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(date.day)}.${two(date.month)}.${date.year}';
}

DateTime? _dayOf(String text) {
  final match = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(text.trim());
  return ttParseIsoDate(
    match == null ? text.trim() : '${match[3]}-${match[2]}-${match[1]}',
  );
}

String _note(String raw) {
  final notes = TimesheetDescription.parse(raw).notes;
  final text = (notes.isEmpty ? raw : notes).replaceAll(_spaces, ' ').trim();
  return text.isEmpty ? '—' : text;
}

String _task(TtInvoiceLine line) {
  final task = line.taskName.trim();
  final note = line.description.trim();
  return note.toLowerCase() == task.toLowerCase() ? '' : task;
}

bool _gives(double rate, double hours, double amount) =>
    rate > 0 &&
    (ttRoundMoney(rate * hours) - ttRoundMoney(amount)).abs() <= 0.011;

double _lineRate(double unit, double hours, double amount) {
  final shown = _shown(hours);
  final byAmount = shown > 0 && amount != 0
      ? ttRoundMoney(amount / shown)
      : 0.0;
  final rate = unit > 0 ? ttRoundMoney(unit) : byAmount;
  if (shown <= 0 || amount <= 0 || _gives(rate, shown, amount)) return rate;
  final raw = (rate - ttRoundMoney(amount / hours)).abs() <= 0.011;
  return raw && _gives(byAmount, shown, amount) ? byAmount : rate;
}

int _rank(String title) {
  final text = title.trim().toLowerCase().replaceAll('ё', 'е');
  if (_ranks[text] case final rank?) return rank;
  if (text.contains('partner') || text == 'партнер') return 0;
  if (text.contains('senior') && text.contains('associate')) return 2;
  if (text.contains('level ii') && text.contains('associate')) return 3;
  if (text.contains('level i') && text.contains('associate')) return 4;
  if (text.contains('junior') && text.contains('associate')) return 7;
  if (text.contains('counsel')) return 1;
  if (text.contains('associate')) return 5;
  if (text.contains('contracts')) return 6;
  if (text.contains('trainee')) return 8;
  return 5000;
}

int _bySeniority(TimeReportPerson a, TimeReportPerson b) {
  final blank = (_blank(a.title) ? 1 : 0) - (_blank(b.title) ? 1 : 0);
  if (blank != 0) return blank;
  if (!_blank(a.title)) {
    final rank = _rank(a.title).compareTo(_rank(b.title));
    if (rank != 0) return rank;
    final title = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    if (title != 0) return title;
  }
  final rate = reportNumber(b.rate).compareTo(reportNumber(a.rate));
  if (rate != 0) return rate;
  final amount = reportNumber(b.amount).compareTo(reportNumber(a.amount));
  return amount != 0
      ? amount
      : a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

List<TimeReportPerson> orderReportPeople(Iterable<TimeReportPerson> rows) {
  final groups = <(String, String), List<TimeReportPerson>>{};
  for (final row in rows.where((row) => !row.isEmpty)) {
    final key = (
      row.initials.trim().toUpperCase(),
      row.name.trim().toLowerCase(),
    );
    (groups[key] ??= []).add(row);
  }
  for (final group in groups.values) {
    group.sort(_bySeniority);
  }
  final people = groups.values.toList()
    ..sort((a, b) => _bySeniority(a.first, b.first));
  return [for (final group in people) ...group];
}

class _Entry {
  const _Entry(this.row, this.kind, this.author, this.hours, this.amount);

  final TimeReportRow row;
  final TtInvoiceLineKind kind;
  final int author;
  final double hours;
  final double amount;
}

bool _billedOverride(List<TtInvoiceLine> lines) {
  bool any(TtInvoiceLineKind kind, {bool? zero}) =>
      lines.any((l) => l.kind == kind && (zero == null || l.isZero == zero));
  return any(TtInvoiceLineKind.manual, zero: false) &&
      (any(TtInvoiceLineKind.time, zero: true) ||
          any(TtInvoiceLineKind.expense, zero: true) ||
          (any(TtInvoiceLineKind.expense, zero: false) &&
              !any(TtInvoiceLineKind.time)));
}

TimeReport buildTimeReport(
  TtInvoice invoice, {
  required List<CombinedStaff> staff,
  Map<String, String> expenseDates = const {},
  bool russian = false,
}) {
  final currency = invoice.currency.isEmpty ? 'USD' : invoice.currency;
  final people = {for (final person in staff) person.id: person};
  final overridden = _billedOverride(invoice.lines);
  String money(double amount) => printMoney(amount, currency);

  String nameOf(int id) {
    final person = people[id];
    final names = [person?.name.trim() ?? '', person?.email.trim() ?? ''];
    return names.firstWhere((n) => n.isNotEmpty, orElse: () => 'User $id');
  }

  final entries = <_Entry>[];
  for (final line in invoice.lines) {
    final amount = overridden && line.isZero
        ? ttRoundMoney(line.sourceAmount ?? 0)
        : line.total;
    final text = line.description.trim();
    switch (line.kind) {
      case TtInvoiceLineKind.time:
        final hours = line.quantity;
        final rate = _lineRate(line.unitAmount, hours, amount);
        entries.add(
          _Entry(
            TimeReportRow(
              date: _dayText(line.workDate),
              initials: line.authorId == 0
                  ? '—'
                  : personInitials(
                      people[line.authorId]?.initials ?? '',
                      people[line.authorId]?.name ?? '',
                    ),
              task: localizeReportTask(_task(line), russian: russian),
              description: _note(line.description),
              hours: hours > 0 ? reportHours(hours) : '',
              rate: rate > 0 ? money(rate) : '',
              amount: money(amount),
            ),
            line.kind,
            line.authorId,
            _shown(hours),
            amount,
          ),
        );
      case TtInvoiceLineKind.expense:
        entries.add(
          _Entry(
            TimeReportRow(
              date: _dayText(expenseDates[line.expenseId] ?? ''),
              initials: '—',
              task: localizeReportTask('Expense', russian: russian),
              description: text.isEmpty ? '—' : text,
              amount: money(amount),
            ),
            line.kind,
            0,
            0,
            amount,
          ),
        );
      case TtInvoiceLineKind.manual || TtInvoiceLineKind.fixedFee:
        if (overridden) continue;
        final fee = line.kind == TtInvoiceLineKind.fixedFee;
        entries.add(
          _Entry(
            TimeReportRow(
              date: '—',
              initials: '—',
              task: localizeReportTask(
                fee ? 'Other' : 'Manual',
                russian: russian,
              ),
              description: text.isEmpty ? '—' : text,
              amount: money(amount),
            ),
            line.kind,
            0,
            0,
            amount,
          ),
        );
    }
  }

  final summary = <TimeReportPerson>[];
  final billed = entries.where((e) => e.kind != TtInvoiceLineKind.expense);
  for (final id in {
    for (final e in billed)
      if (e.author != 0) e.author,
  }) {
    final own = billed.where((e) => e.author == id).toList();
    final byRate = <double, (double, double)>{};
    for (final e in own) {
      final rate = ttRoundMoney(reportNumber(e.row.rate));
      if (rate <= 0 || e.hours <= 0) continue;
      final (hours, amount) = byRate[rate] ?? (0.0, 0.0);
      byRate[rate] = (hours + e.hours, amount + e.amount);
    }
    final hours = own.fold<double>(0, (sum, e) => sum + e.hours);
    final amount = own.fold<double>(0, (sum, e) => sum + e.amount);
    final rates = byRate.keys.toList()..sort((a, b) => b.compareTo(a));
    if (rates.isEmpty) rates.add(0);
    final restHours =
        hours - byRate.values.fold<double>(0, (sum, v) => sum + v.$1);
    final restAmount =
        amount - byRate.values.fold<double>(0, (sum, v) => sum + v.$2);
    final position = people[id]?.position.trim() ?? '';
    for (final (i, rate) in rates.indexed) {
      final (ownHours, ownAmount) = byRate[rate] ?? (0.0, 0.0);
      summary.add(
        TimeReportPerson(
          initials: personInitials(
            people[id]?.initials ?? '',
            people[id]?.name ?? '',
          ),
          name: nameOf(id),
          title: i > 0
              ? ''
              : position.isEmpty
              ? '—'
              : position,
          hours: reportHours(ownHours + (i == 0 ? restHours : 0)),
          rate: rate > 0 ? money(rate) : '—',
          amount: money(ownAmount + (i == 0 ? restAmount : 0)),
        ),
      );
    }
  }
  final other = ttRoundMoney(
    billed
        .where((e) => e.author == 0)
        .fold<double>(0, (sum, e) => sum + e.amount),
  );
  if (other != 0) {
    summary.add(
      TimeReportPerson(
        initials: '—',
        name: russian ? 'Прочие начисления' : 'Other charges',
        title: '—',
        rate: '—',
        amount: money(other),
      ),
    );
  }

  List<TimeReportRow> rows(bool Function(_Entry e) test) => [
    for (final e in entries)
      if (test(e)) e.row,
  ];
  final time = rows(
    (e) =>
        e.kind == TtInvoiceLineKind.time || e.kind == TtInvoiceLineKind.manual,
  );
  final fees = rows((e) => e.kind == TtInvoiceLineKind.fixedFee);
  final expenses = rows((e) => e.kind == TtInvoiceLineKind.expense);
  return settleTimeReport(
    TimeReport(
      currency: currency,
      time: time,
      fixedFees: fees,
      expenses: expenses,
      people: orderReportPeople(summary),
      timeAmount: money(_amountOf(time)),
      fixedFeesAmount: fees.isEmpty ? '' : money(_amountOf(fees)),
      expensesAmount: expenses.isEmpty ? '' : money(_amountOf(expenses)),
      totalAmount: money(
        ttRoundMoney(billed.fold<double>(0, (sum, e) => sum + e.amount)),
      ),
    ),
  );
}

bool _isMehnat(TimeReportRow row) => row.task.toLowerCase().contains('mehnat');

bool _isFixedFee(TimeReportRow row) {
  if (reportNumber(row.hours) != 0 ||
      !_blank(row.rate) ||
      !_blank(row.initials) ||
      !_blank(row.date)) {
    return false;
  }
  return {'other', 'прочее'}.contains(row.task.trim().toLowerCase()) ||
      _genericFees.contains(row.description.trim().toLowerCase());
}

TimeReport settleTimeReport(TimeReport report) {
  String money(double amount) => printMoney(amount, report.currency);
  final moved = report.time.where((r) => _isMehnat(r) || _isFixedFee(r));
  final mehnatMoved = moved.where(_isMehnat).toList();
  final feesMoved = moved.where((r) => !_isMehnat(r)).toList();
  TimeReportRow rounded(TimeReportRow row) => row.hours.trim().isEmpty
      ? row
      : row.copyWith(hours: reportHours(reportNumber(row.hours)));

  final time = [
    for (final row in report.time)
      if (!_isMehnat(row) && !_isFixedFee(row)) rounded(row),
  ];
  final mehnat = [
    for (final row in [...report.mehnat, ...mehnatMoved]) rounded(row),
  ];
  final fees = [...report.fixedFees, ...feesMoved];
  final hourly = [
    ...time,
    for (final row in mehnat)
      if (reportNumber(row.hours) > 0 && reportNumber(row.rate) > 0) row,
  ];
  String key(String initials) => initials.trim().toUpperCase();
  final rowsOf = <String, int>{};
  for (final person in report.people) {
    rowsOf.update(key(person.initials), (n) => n + 1, ifAbsent: () => 1);
  }
  return report.copyWith(
    time: time,
    mehnat: mehnat,
    fixedFees: fees,
    timeHours: time.isEmpty ? '' : reportHours(_hoursOf(time)),
    timeAmount: mehnatMoved.isNotEmpty || feesMoved.isNotEmpty
        ? money(_amountOf(time))
        : null,
    mehnatHours: mehnat.isEmpty ? '' : reportHours(_hoursOf(mehnat)),
    mehnatAmount: mehnatMoved.isNotEmpty || report.mehnatAmount.isEmpty
        ? (mehnat.isEmpty ? '' : money(_amountOf(mehnat)))
        : null,
    fixedFeesAmount: feesMoved.isNotEmpty || report.fixedFeesAmount.isEmpty
        ? (fees.isEmpty ? '' : money(_amountOf(fees)))
        : null,
    totalHours: hourly.isEmpty ? null : reportHours(_hoursOf(hourly)),
    people: [
      for (final person in report.people)
        () {
          final code = key(person.initials);
          final own = hourly.where((row) => key(row.initials) == code);
          return _blank(code) || rowsOf[code] != 1 || own.isEmpty
              ? person
              : person.copyWith(hours: reportHours(_hoursOf(own)));
        }(),
    ],
  );
}

String? _repairedRate(String hours, String rate, String amount, String code) {
  final shown = reportNumber(hours);
  final old = reportNumber(rate);
  final sum = reportNumber(amount);
  if (shown <= 0 || old <= 0 || sum <= 0 || _gives(old, shown, sum)) {
    return null;
  }
  final fixed = ttRoundMoney(sum / shown);
  return _shown(sum / old) == shown && _gives(fixed, shown, sum)
      ? printMoney(fixed, code)
      : null;
}

TimeReport repairReportRates(TimeReport report) {
  final code = report.currency;
  final time = [
    for (final row in report.time)
      row.copyWith(rate: _repairedRate(row.hours, row.rate, row.amount, code)),
  ];
  final hoursByRate = <String, Map<double, double>>{};
  for (final row in time) {
    final rate = ttRoundMoney(reportNumber(row.rate));
    final hours = reportNumber(row.hours);
    if (_blank(row.initials) || rate <= 0 || hours <= 0) continue;
    (hoursByRate[row.initials.trim().toUpperCase()] ??= {}).update(
      rate,
      (sum) => sum + hours,
      ifAbsent: () => hours,
    );
  }
  String? main(String initials, String hours, String rate, String amount) {
    final rates = hoursByRate[initials.trim().toUpperCase()];
    if (rates == null) return null;
    final best = rates.entries.reduce(
      (a, b) =>
          b.value > a.value || (b.value == a.value && b.key < a.key) ? b : a,
    );
    final shown = reportNumber(hours);
    final sum = reportNumber(amount);
    final own = reportNumber(rate);
    return best.key != own &&
            shown > 0 &&
            sum > 0 &&
            _gives(own, shown, sum) &&
            _gives(best.key, shown, sum)
        ? printMoney(best.key, code)
        : null;
  }

  final fixedTime = [
    for (final row in time)
      row.copyWith(rate: main(row.initials, row.hours, row.rate, row.amount)),
  ];
  final people = [
    for (final person in report.people)
      () {
        final row = person.copyWith(
          rate: _repairedRate(person.hours, person.rate, person.amount, code),
        );
        return row.copyWith(
          rate: main(row.initials, row.hours, row.rate, row.amount),
        );
      }(),
  ];
  final next = report.copyWith(time: fixedTime, people: people);
  if (next == report) return report;
  final merged = <TimeReportPerson>[];
  for (final row in people) {
    final at = merged.indexWhere(
      (other) =>
          !_blank(row.initials) &&
          reportNumber(row.hours) > 0 &&
          reportNumber(row.rate) > 0 &&
          other.initials.trim().toUpperCase() ==
              row.initials.trim().toUpperCase() &&
          other.name.trim().toLowerCase() == row.name.trim().toLowerCase() &&
          reportNumber(other.rate) == reportNumber(row.rate),
    );
    if (at < 0) {
      merged.add(row);
      continue;
    }
    final other = merged[at];
    merged[at] = other.copyWith(
      title: _blank(other.title) ? row.title : null,
      hours: reportHours(reportNumber(other.hours) + reportNumber(row.hours)),
      amount: printMoney(
        reportNumber(other.amount) + reportNumber(row.amount),
        code,
      ),
    );
  }
  return next.copyWith(people: orderReportPeople(merged));
}

TimeReport _withBilledExpenses(TimeReport report, TtInvoice invoice) {
  final billed = [
    for (final line in invoice.lines)
      if (line.kind == TtInvoiceLineKind.expense && !line.isZero)
        ttRoundMoney(line.total),
  ];
  if (billed.isEmpty || billed.length != report.expenses.length) return report;
  final same = [
    for (final (i, row) in report.expenses.indexed)
      (reportNumber(row.amount) - billed[i]).abs() < 0.005,
  ].every((ok) => ok);
  if (same) return report;
  return report.copyWith(
    expenses: [
      for (final (i, row) in report.expenses.indexed)
        row.copyWith(amount: printMoney(billed[i], report.currency)),
    ],
    expensesAmount: printMoney(
      ttRoundMoney(billed.fold(0, (sum, value) => sum + value)),
      report.currency,
    ),
  );
}

List<TimeReportRow> _withSavedWording(
  List<TimeReportRow> live,
  List<TimeReportRow> saved,
  Object Function(TimeReportRow row) key,
) {
  final left = [...saved];
  return [
    for (final row in live)
      () {
        final at = left.indexWhere((other) => key(other) == key(row));
        if (at < 0) return row;
        final other = left.removeAt(at);
        return row.copyWith(
          description: _blank(other.description) ? null : other.description,
          task: row.task.isEmpty ? other.task : null,
        );
      }(),
  ];
}

TimeReport invoiceTimeReport(
  TtInvoice invoice, {
  required List<CombinedStaff> staff,
  Map<String, String> expenseDates = const {},
  bool russian = false,
}) {
  final saved = invoice.document?.timeReport;
  final hasSaved = saved != null && !saved.isEmpty;
  if (hasSaved && invoice.document!.manual) {
    return _withBilledExpenses(
      settleTimeReport(repairReportRates(saved)),
      invoice,
    );
  }
  final live = buildTimeReport(
    invoice,
    staff: staff,
    expenseDates: expenseDates,
    russian: russian,
  );
  if (!hasSaved) return live;
  if (live.isEmpty) return settleTimeReport(repairReportRates(saved));
  Object work(TimeReportRow row) => (
    row.date.trim(),
    row.initials.trim().toUpperCase(),
    reportNumber(row.hours),
  );
  Object cost(TimeReportRow row) => (row.date.trim(), reportNumber(row.amount));
  return live.copyWith(
    time: _withSavedWording(live.time, saved.time, work),
    fixedFees: _withSavedWording(live.fixedFees, saved.fixedFees, cost),
    expenses: _withSavedWording(live.expenses, saved.expenses, cost),
    title: saved.title,
  );
}

bool needsLiveReport(TtInvoice invoice) {
  final document = invoice.document;
  if (document?.combined != null) return false;
  final saved = document?.timeReport;
  return document?.manual != true || saved == null || saved.isEmpty;
}

String fixedFeeScope(TimeReportRow row) {
  final text = row.description.trim();
  final generic = _blank(text) || _genericFees.contains(text.toLowerCase());
  return generic && !_blank(row.task) ? row.task : row.description;
}

({String note, String name}) splitInitiator(String text) {
  final at = [
    '/',
    '*',
    '=',
  ].map(text.lastIndexOf).reduce((a, b) => a > b ? a : b);
  final name = at < 0 ? '' : text.substring(at + 1).trim();
  return name.isEmpty
      ? (note: text, name: '')
      : (note: text.substring(0, at).trimRight(), name: name);
}

String timeReportTitle(
  TimeReport report, {
  required String period,
  required bool russian,
}) {
  final months = {
    for (final row in [...report.time, ...report.expenses, ...report.mehnat])
      if (_dayOf(row.date) case final day?) DateTime(day.year, day.month),
  }.toList()..sort();
  final custom = report.title.trim();
  final generated = _generatedTitle.hasMatch(custom.replaceAll(_spaces, ' '));
  if (custom.isNotEmpty && !(generated && _namesOther(custom, months))) {
    return custom;
  }
  final shown = months.isEmpty ? period : printMonths(months, russian: russian);
  return (russian
          ? 'Отчёт о времени за услуги, оказанные в $shown'
          : 'Time report for services provided in $shown')
      .toUpperCase();
}

bool _namesOther(String title, List<DateTime> months) {
  if (months.isEmpty) return false;
  final words = title.toLowerCase().split(RegExp('[^a-zа-яё0-9]+'));
  for (final (i, word) in words.indexed) {
    final month = printMonthNumber(word);
    if (month == 0) continue;
    final year = i + 1 < words.length ? int.tryParse(words[i + 1]) : null;
    if (!months.any(
      (m) => m.month == month && (year == null || m.year == year),
    )) {
      return true;
    }
  }
  return false;
}
