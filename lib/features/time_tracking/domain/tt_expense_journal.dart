import 'package:equatable/equatable.dart';

import '../../expenses/domain/entities/expense.dart';
import 'entities/timesheet_project_option.dart';

enum JournalStatus { pending, approved, rejected }

JournalStatus journalStatusOf(ExpenseStatus s) => switch (s) {
  ExpenseStatus.approved ||
  ExpenseStatus.paid ||
  ExpenseStatus.closed ||
  ExpenseStatus.notReimbursable => JournalStatus.approved,
  ExpenseStatus.rejected || ExpenseStatus.withdrawn => JournalStatus.rejected,
  _ => JournalStatus.pending,
};

String journalStatusLabel(JournalStatus s) => switch (s) {
  JournalStatus.approved => 'Одобрено',
  JournalStatus.pending => 'На проверке',
  JournalStatus.rejected => 'Отклонено',
};

String journalProjectLabel(TimesheetProjectOption p) {
  final c = p.clientName.trim();
  return c.isEmpty ? p.name.trim() : '${p.name.trim()} ($c)';
}

List<TimesheetProjectOption> journalProjects(
  Iterable<TimesheetProjectOption> all,
) {
  final list = all.where((p) => !p.isClosed && !p.isArchived).toList()
    ..sort((a, b) {
      final c = a.clientName.toLowerCase().compareTo(
        b.clientName.toLowerCase(),
      );
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return list;
}

String pickJournalProject(
  List<TimesheetProjectOption> options, {
  String? previous,
}) {
  if (options.isEmpty) return '';
  if (previous != null && options.any((p) => p.id == previous)) return previous;
  return options.first.id;
}

class JournalAmount {
  const JournalAmount(this.amount, this.currency, {this.paidInUzs});

  final double amount;
  final String currency;
  final double? paidInUzs;
}

JournalAmount journalAmountOf(Expense e, String projectCurrency) {
  final cur = projectCurrency.trim().isEmpty
      ? 'USD'
      : projectCurrency.trim().toUpperCase();
  final uzs = e.amount;
  final eq = e.equivalentAmount ?? 0;
  final rate = e.exchangeRate ?? 0;
  final fallback = rate > 0 ? uzs / rate : uzs;
  final uzsRounded = uzs > 0 ? uzs.roundToDouble() : 0.0;
  final book = eq > 0 ? eq : fallback;
  if (cur == 'UZS') {
    return JournalAmount(uzsRounded > 0 ? uzsRounded : book, cur);
  }
  return JournalAmount(
    book,
    cur,
    paidInUzs: uzsRounded > 0 ? uzsRounded : null,
  );
}

String formatJournalMoney(double n, String currency) {
  final c = currency.trim().toUpperCase();
  final decimals = const {'USD', 'EUR', 'GBP', 'RUB'}.contains(c);
  final fixed = n.toStringAsFixed(decimals ? 2 : (n % 1 == 0 ? 0 : 2));
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]} ',
  );
  return '${parts.length > 1 ? '$whole,${parts[1]}' : whole} $currency';
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime weekMonday(DateTime d) =>
    _day(d).subtract(Duration(days: d.weekday - 1));

class JournalWeek extends Equatable {
  const JournalWeek({
    required this.monday,
    required this.items,
    required this.total,
    required this.status,
    required this.currency,
  });

  final DateTime monday;
  final List<Expense> items;
  final double total;
  final JournalStatus status;
  final String currency;

  String get key =>
      '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';

  @override
  List<Object?> get props => [monday, items, total, status, currency];
}

JournalStatus weekStatusOf(Iterable<JournalStatus> statuses) {
  if (statuses.contains(JournalStatus.pending)) return JournalStatus.pending;
  if (statuses.contains(JournalStatus.rejected)) return JournalStatus.rejected;
  return JournalStatus.approved;
}

List<JournalWeek> groupJournalByWeek(
  Iterable<Expense> items,
  String projectCurrency,
) {
  final map = <DateTime, List<Expense>>{};
  for (final e in items) {
    final date = e.date ?? DateTime.now();
    map.putIfAbsent(weekMonday(date), () => []).add(e);
  }
  final weeks = map.entries.toList()..sort((a, b) => b.key.compareTo(a.key));
  return [
    for (final w in weeks)
      JournalWeek(
        monday: w.key,
        items: w.value
          ..sort(
            (a, b) => (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0)),
          ),
        total: w.value.fold(
          0,
          (sum, e) => sum + journalAmountOf(e, projectCurrency).amount,
        ),
        status: weekStatusOf(w.value.map((e) => journalStatusOf(e.status))),
        currency: journalAmountOf(w.value.first, projectCurrency).currency,
      ),
  ];
}

const _monthsShort = [
  'янв.',
  'февр.',
  'мар.',
  'апр.',
  'мая',
  'июн.',
  'июл.',
  'авг.',
  'сент.',
  'окт.',
  'нояб.',
  'дек.',
];

const _weekdaysShort = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

String formatJournalWeek(DateTime monday) {
  final end = monday.add(const Duration(days: 6));
  return '${monday.day} ${_monthsShort[monday.month - 1]} – '
      '${end.day} ${_monthsShort[end.month - 1]} ${end.year} г.';
}

(String, String) formatJournalDay(DateTime d) =>
    (_weekdaysShort[d.weekday - 1], '${d.day} ${_monthsShort[d.month - 1]}');

const expenseCurrencies = ['UZS', 'USD', 'EUR', 'RUB', 'GBP'];

const expenseCurrencyLabels = {
  'UZS': 'Сум',
  'USD': 'Доллары',
  'EUR': 'Евро',
  'RUB': 'Рубли',
  'GBP': 'Фунты',
};

bool needsForeignUsdRate(String currency) =>
    const {'RUB', 'GBP', 'EUR'}.contains(currency);

const expensePaymentMethods = {
  'cash': 'Наличные/Личная карта',
  'transfer': 'Перечисление',
  'card': 'Корпоративная карта офиса',
};

const expenseAttachmentMaxCount = 10;
const expenseAttachmentMaxBytes = 15 * 1024 * 1024;

double? parseExpenseMoney(String raw) {
  final v = double.tryParse(
    raw.trim().replaceAll(' ', '').replaceAll(' ', '').replaceAll(',', '.'),
  );
  return v != null && v.isFinite ? v : null;
}

double _round2(double v) => (v * 100).roundToDouble() / 100;

double computeAmountUzs({
  required String currency,
  required double amount,
  required double uzsPerUsd,
  double? foreignPerUsd,
}) {
  if (amount <= 0) return 0;
  if (currency == 'UZS') return _round2(amount);
  if (uzsPerUsd <= 0) return 0;
  if (currency == 'USD') return _round2(amount * uzsPerUsd);
  if (foreignPerUsd == null || foreignPerUsd <= 0) return 0;
  return _round2(amount / foreignPerUsd * uzsPerUsd);
}

double? convertUzsTo(String currency, double uzs, CbuRates rates) {
  final c = currency.toUpperCase();
  if (c == 'UZS') return uzs;
  final unit = rates.uzsPerUnit[c];
  if (unit == null || unit <= 0) return null;
  return uzs / unit;
}

String cardDigits(String raw) => raw.replaceAll(RegExp(r'\D'), '');

class ClientExpenseDraft {
  const ClientExpenseDraft({
    required this.description,
    required this.amount,
    required this.currency,
    required this.paymentMethod,
    required this.cardNumber,
    required this.categoryId,
    required this.categoriesCount,
    required this.attachments,
    required this.rates,
    this.foreignPerUsd,
  });

  final String description;
  final String amount;
  final String currency;
  final String? paymentMethod;
  final String cardNumber;
  final String? categoryId;
  final int categoriesCount;
  final int attachments;
  final CbuRates? rates;
  final String? foreignPerUsd;
}

Map<String, String> validateClientExpense(
  ClientExpenseDraft d, {
  required bool forSubmit,
}) {
  final e = <String, String>{};
  if (d.description.trim().isEmpty) e['description'] = 'Обязательное поле';
  final amt = parseExpenseMoney(d.amount);
  if (amt == null || amt <= 0) e['amount'] = 'Укажите сумму больше 0';
  if (d.rates == null) e['rate'] = 'Подождите загрузки курса ЦБ РУз';
  if (needsForeignUsdRate(d.currency)) {
    final fx = parseExpenseMoney(d.foreignPerUsd ?? '');
    if (fx == null || fx <= 0) {
      e['foreignPerUsd'] =
          'Укажите, сколько единиц валюты за 1 USD (например, 90 для рубля)';
    }
  }
  if ((d.paymentMethod ?? '').isEmpty) {
    e['paymentMethod'] = 'Выберите способ оплаты';
  }
  if (d.paymentMethod == 'cash') {
    final digits = cardDigits(d.cardNumber);
    if (digits.isEmpty) {
      e['card'] = 'Укажите номер карты для возмещения';
    } else if (digits.length != 16) {
      e['card'] = 'Номер карты должен содержать 16 цифр';
    }
  }
  if (d.attachments > expenseAttachmentMaxCount) {
    e['attachments'] =
        'Можно приложить не более $expenseAttachmentMaxCount файлов';
  } else if (forSubmit && d.attachments < 1) {
    e['attachments'] = 'Для возмещаемого расхода приложите документ для оплаты';
  }
  if (forSubmit && d.categoriesCount > 0 && (d.categoryId ?? '').isEmpty) {
    e['category'] = 'Выберите категорию расхода';
  }
  return e;
}
