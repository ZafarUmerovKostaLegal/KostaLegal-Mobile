import 'dart:math' as math;

import 'entities/tt_combined_invoice.dart';
import 'entities/tt_invoice.dart';
import 'entities/tt_partner_confirmation.dart';
import 'timesheet_description.dart';
import 'tt_invoice_logic.dart';

const combinedMaxPayers = 6;
const combinedServiceDefault = 'Fees for services under several projects';
const combinedFeeDefault = 'Fees for services';

final _mehnat = RegExp('mehnat', caseSensitive: false);
final _storedInitials = RegExp(r'^[A-ZА-Я]{1,8}$');

List<double> equalPercents(int count) {
  final n = math.max(1, count);
  final base = (10000 / n).floor() / 100;
  return [
    for (var i = 0; i < n; i++)
      i == n - 1 ? ttRoundMoney(100 - base * (n - 1)) : base,
  ];
}

List<double> splitByPercents(double total, List<double> percents) {
  final sum = percents.fold<double>(0, (a, b) => a + b);
  if (percents.isEmpty || sum <= 0) return const [];
  final cents = (total * 100).round();
  final parts = [for (final p in percents) (cents * p / sum + 1e-9).floor()];
  var rest = cents - parts.fold<int>(0, (a, b) => a + b);
  for (var i = parts.length - 1; rest > 0; rest--) {
    parts[i]++;
    i = (i - 1 + parts.length) % parts.length;
  }
  return [for (final p in parts) p / 100];
}

String? splitProblem(List<CombinedPayer> payers) {
  if (payers.any((p) => p.clientId.isEmpty)) {
    return 'Выберите компанию в каждой строке';
  }
  if ({for (final p in payers) p.clientId}.length != payers.length) {
    return 'Одна компания выбрана дважды';
  }
  if (payers.any((p) => !p.percent.isFinite || p.percent <= 0)) {
    return 'Доля каждой компании должна быть больше 0%';
  }
  final sum = payers.fold<double>(0, (a, p) => a + p.percent);
  if ((sum - 100).abs() > 0.011) {
    return 'Сумма долей ${ttMoneyInput(sum)}%, а должно быть 100%';
  }
  return null;
}

Set<String> combinedCurrencies(Iterable<CombinedPack> packs) => {
  for (final pack in packs)
    for (final line in pack.time)
      if (line.currency.isNotEmpty && line.amount != 0) line.currency,
};

String combinedCurrency(Iterable<CombinedPack> packs, String fallback) =>
    combinedCurrencies(packs).firstOrNull ??
    (fallback.isEmpty ? 'USD' : fallback);

double combinedHours(TtUnbilledTime line) => line.billableHours ?? line.hours;

String? combinedMoneyProblem(List<CombinedPack> packs, String currency) {
  final currencies = combinedCurrencies(packs);
  if (currencies.length > 1) {
    return 'Время в проектах посчитано в разных валютах: '
        '${currencies.join(', ')}. Сложить их в один счёт нельзя — оставьте '
        'проекты в одной валюте.';
  }
  if (packs.any((p) => ttExpensesIn(currency, p.expenses) == null)) {
    return currency == 'UZS'
        ? 'У части расходов нет суммы в сумах, поэтому включить их в счёт '
              'нельзя.'
        : 'Расходы хранятся в долларах и сумах, а счёт — в $currency. '
              'Выставьте их отдельно или исключите из счёта.';
  }
  return null;
}

List<CombinedShare> combinedShares(
  List<CombinedPack> packs,
  CombinedAllocation allocation,
  String currency,
) {
  final fees = [
    for (final p in packs) p.time.fold<double>(0, (sum, t) => sum + t.amount),
  ];
  final expenses = [
    for (final p in packs) ttExpensesIn(currency, p.expenses) ?? 0.0,
  ];
  final allFees = fees.fold<double>(0, (a, b) => a + b);
  final allExpenses = expenses.fold<double>(0, (a, b) => a + b);
  final count = math.max(packs.length, 1);
  final equal = allocation == CombinedAllocation.equal;
  return [
    for (final (i, pack) in packs.indexed)
      () {
        final ownFees = equal ? allFees / count : fees[i];
        final ownExpenses = equal ? allExpenses / count : expenses[i];
        return CombinedShare(
          name: pack.project.name,
          clientName: pack.clientName,
          percent: equal || allFees <= 0
              ? 100 / count
              : fees[i] / allFees * 100,
          fees: ownFees,
          expenses: ownExpenses,
          total: ownFees + ownExpenses,
        );
      }(),
  ];
}

String combinedShareNote(List<CombinedShare> shares) => [
  'Shared amounts',
  for (final s in shares)
    '${s.name}${s.clientName.isEmpty ? '' : ' (${s.clientName})'}: '
        '${s.percent.toStringAsFixed(2)}% · '
        'fees ${s.fees.toStringAsFixed(2)} · '
        'expenses ${s.expenses.toStringAsFixed(2)} · '
        'TO BE INVOICED ${s.total.toStringAsFixed(2)}',
].join('\n');

typedef PayerRow = ({
  String clientId,
  String name,
  double percent,
  double amount,
});

String combinedSplitNote(
  List<PayerRow> payers,
  int index,
  double total,
  String currency,
) => [
  'Split invoice ${index + 1} of ${payers.length}: '
      '${payers[index].percent.toStringAsFixed(2)}% of the total '
      '$currency ${total.toStringAsFixed(2)}',
  for (final (i, p) in payers.indexed)
    '${i + 1}. ${p.name}: ${p.percent.toStringAsFixed(2)}% · '
        '$currency ${p.amount.toStringAsFixed(2)}',
].join('\n');

TtPartnerConfirmation? ttConfirmedCovering(
  Iterable<TtPartnerConfirmation> items,
  String projectId,
  String from,
  String to,
) {
  TtPartnerConfirmation? best;
  for (final item in items) {
    if (!item.isFullyConfirmed ||
        item.projectId != projectId ||
        item.dateFrom.compareTo(from) > 0 ||
        item.dateTo.compareTo(to) < 0) {
      continue;
    }
    if (best == null || item.createdAt.compareTo(best.createdAt) > 0) {
      best = item;
    }
  }
  return best;
}

({String from, String to})? combinedConfirmedPeriod(
  Iterable<TtPartnerConfirmation> items,
  Iterable<String> projectIds,
) {
  final latest = [for (final id in projectIds) ?ttLatestConfirmed(items, id)];
  if (latest.isEmpty) return null;
  final starts = [for (final c in latest) c.dateFrom]..sort();
  final ends = [for (final c in latest) c.dateTo]..sort();
  return (from: starts.first, to: ends.last);
}

String personInitials(String stored, String name) {
  final code = stored.trim().toUpperCase().replaceAll('Ё', 'Е');
  if (_storedInitials.hasMatch(code)) return code;
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return '—';
  final letters = words.length == 1
      ? words.first.substring(0, 1)
      : words.first.substring(0, 1) + words.last.substring(0, 1);
  return letters.toUpperCase().replaceAll('Ё', 'Е');
}

({String task, String description}) combinedTask(String raw, String taskName) {
  final linked = taskName.trim();
  final text = raw.trim();
  final parsed = TimesheetDescription.parse(raw);
  final note = parsed.notes.isEmpty ? text : parsed.notes;
  return (task: linked, description: note.isEmpty ? '—' : note);
}

bool isFlatFee(CombinedLine line) =>
    line.flatFee || _mehnat.hasMatch(line.task);

double lineRate(CombinedLine line) {
  if (isFlatFee(line)) return line.amount;
  if (line.rate > 0) return line.rate;
  return line.hours > 0 ? line.amount / line.hours : 0;
}

List<CombinedLine> _sorted(Iterable<CombinedLine> lines) =>
    [...lines]..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      return (a.initials.isEmpty ? a.user : a.initials).compareTo(
        b.initials.isEmpty ? b.user : b.initials,
      );
    });

List<CombinedLine> hourlyLines(Iterable<CombinedLine> lines) =>
    _sorted(lines.where((line) => !isFlatFee(line)));

List<CombinedLine> flatFeeLines(Iterable<CombinedLine> lines) =>
    _sorted(lines.where(isFlatFee));

String flatFeeTitle(Iterable<CombinedLine> lines) {
  final tasks = {
    for (final line in lines)
      if (line.task.trim().isNotEmpty) line.task.trim(),
  };
  if (tasks.length != 1) return 'Fixed-fee services';
  return _mehnat.hasMatch(tasks.single) ? 'My Mehnat' : tasks.single;
}

List<CombinedPerson> peopleOf(
  Iterable<CombinedLine> lines,
  String Function(CombinedLine line) titleOf,
) {
  final rows = <(String, String, bool, double), CombinedPerson>{};
  final order = <String, int>{};
  for (final line in lines) {
    final flat = isFlatFee(line);
    final rate = ttRoundMoney(lineRate(line));
    final key = (line.initials, line.user, flat, rate);
    final row = rows[key];
    order.putIfAbsent(line.user, () => order.length);
    rows[key] = CombinedPerson(
      initials: line.initials.isEmpty ? line.user : line.initials,
      name: line.user,
      title: row?.title ?? titleOf(line),
      hours: (row?.hours ?? 0) + (flat ? 0 : line.hours),
      rate: rate,
      amount: (row?.amount ?? 0) + line.amount,
      entries: flat ? (row?.entries ?? 0) + 1 : null,
    );
  }
  return rows.values.toList()..sort((a, b) {
    final byPerson = order[a.name]!.compareTo(order[b.name]!);
    if (byPerson != 0) return byPerson;
    final byKind = (a.entries == null ? 0 : 1) - (b.entries == null ? 0 : 1);
    return byKind != 0 ? byKind : b.rate.compareTo(a.rate);
  });
}

String _titleIn(CombinedReport report, CombinedLine line) {
  for (final p in report.people) {
    if (p.initials == line.initials || p.name == line.user) return p.title;
  }
  return '—';
}

bool _averaged(List<CombinedPerson> rows, List<CombinedLine> lines) {
  if (rows.any((r) => r.entries != null) ||
      {for (final r in rows) r.name}.length != rows.length ||
      peopleOf(lines, (_) => '').length <= rows.length) {
    return false;
  }
  return rows.every((row) {
    final own = lines.where((line) => line.user == row.name);
    final amount = own.fold<double>(0, (sum, l) => sum + l.amount);
    final hours = own.fold<double>(0, (sum, l) => sum + l.hours);
    return own.isNotEmpty &&
        (amount - row.amount).abs() < 0.5 &&
        (hours - row.hours).abs() < 0.01;
  });
}

List<CombinedPerson> reportPeople(CombinedReport report) {
  final lines = [for (final p in report.projects) ...p.lines];
  return _averaged(report.people, lines)
      ? peopleOf(lines, (line) => _titleIn(report, line))
      : report.people;
}

List<CombinedPerson> projectPeople(
  CombinedReport report,
  CombinedProject project,
) => project.summary.isNotEmpty && !_averaged(project.summary, project.lines)
    ? project.summary
    : peopleOf(project.lines, (line) => _titleIn(report, line));

List<CombinedExpense> projectExpenses(CombinedReport report, int index) {
  final name = report.projects[index].name.trim();
  if (report.expenses.any((e) => e.projectName.trim().isNotEmpty)) {
    return [
      for (final e in report.expenses)
        if (e.projectName.trim() == name) e,
    ];
  }
  return index == report.projects.length - 1 ? report.expenses : const [];
}

CombinedReport combinedReport({
  required String feeTitle,
  required String currency,
  required CombinedLayout layout,
  required List<CombinedPack> packs,
  required List<CombinedShare> shares,
  required List<CombinedStaff> staff,
}) {
  final byId = {for (final person in staff) person.id: person};
  final titles = <String, String>{};
  final projects = [
    for (final pack in packs)
      if (pack.time.isNotEmpty)
        CombinedProject(
          name: pack.project.name,
          lines: [
            for (final entry in pack.time)
              _line(entry, byId[entry.userId], titles),
          ],
        ),
  ];
  final title = feeTitle.trim();
  return CombinedReport(
    feeTitle: title.isEmpty ? combinedFeeDefault : title,
    currency: currency,
    layout: layout,
    projects: projects,
    people: peopleOf([
      for (final p in projects) ...p.lines,
    ], (line) => titles[line.user] ?? '—'),
    expenses: [
      for (final pack in packs)
        for (final e in pack.expenses)
          CombinedExpense(
            description: e.description.isEmpty ? '—' : e.description,
            date: e.date,
            amount: currency == 'UZS' ? e.amountUzs : e.amountUsd,
            projectName: pack.project.name,
          ),
    ],
    shares: shares,
    totalHours: [
      for (final p in packs) ...p.time,
    ].fold(0, (sum, t) => sum + combinedHours(t)),
    totalFees: ttRoundMoney(
      [for (final p in packs) ...p.time].fold(0, (sum, t) => sum + t.amount),
    ),
    totalExpenses: ttRoundMoney(
      packs.fold(
        0,
        (sum, p) => sum + (ttExpensesIn(currency, p.expenses) ?? 0),
      ),
    ),
  );
}

CombinedLine _line(
  TtUnbilledTime entry,
  CombinedStaff? person,
  Map<String, String> titles,
) {
  final names = [person?.name ?? '', person?.email ?? ''];
  final name = names.firstWhere(
    (n) => n.trim().isNotEmpty,
    orElse: () => 'ID ${entry.userId}',
  );
  final position = person?.position.trim() ?? '';
  titles[name] = position.isEmpty ? '—' : position;
  final split = combinedTask(entry.description, entry.taskName);
  final hours = combinedHours(entry);
  final flat = entry.flatFee || _mehnat.hasMatch(split.task);
  return CombinedLine(
    date: entry.workDate,
    user: name,
    initials: personInitials(person?.initials ?? '', name),
    task: split.task,
    description: split.description,
    hours: hours,
    rate: flat ? entry.amount : (hours > 0 ? entry.amount / hours : 0),
    amount: entry.amount,
    flatFee: flat,
  );
}
