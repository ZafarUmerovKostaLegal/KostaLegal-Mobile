import 'dart:math' as math;

import 'entities/expense.dart';

const expenseCurrencies = ['UZS', 'USD', 'EUR', 'RUB', 'GBP'];

const expenseCurrencyLabels = {
  'UZS': 'Сум',
  'USD': 'Доллары',
  'EUR': 'Евро',
  'RUB': 'Рубли',
  'GBP': 'Фунты',
};

const expenseAttachmentMaxCount = 10;
const expenseAttachmentMaxBytes = 15 * 1024 * 1024;
const expenseAttachmentCountMessage =
    'К расходу можно прикрепить не больше $expenseAttachmentMaxCount файлов';
const expenseCardDigits = 16;

bool needsForeignUsdRate(String currency) =>
    const {'RUB', 'GBP', 'EUR'}.contains(currency);

double? parseExpenseMoney(String raw) {
  final v = double.tryParse(
    raw.replaceAll(RegExp(r'[\s\u00a0]'), '').replaceAll(',', '.'),
  );
  return v != null && v.isFinite ? v : null;
}

double roundMoney(double v) => (v * 100).roundToDouble() / 100;

String expenseMoneyText(double v) =>
    v.truncateToDouble() == v ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

double computeAmountUzs({
  required String currency,
  required double amount,
  required double uzsPerUsd,
  double? foreignPerUsd,
}) {
  if (amount <= 0) return 0;
  if (currency == 'UZS') return roundMoney(amount);
  if (uzsPerUsd <= 0) return 0;
  if (currency == 'USD') return roundMoney(amount * uzsPerUsd);
  if (foreignPerUsd == null || foreignPerUsd <= 0) return 0;
  return roundMoney(amount / foreignPerUsd * uzsPerUsd);
}

double? amountFromUzs({
  required double uzs,
  required String currency,
  required double uzsPerUsd,
  double? foreignPerUsd,
}) {
  if (uzs <= 0) return null;
  if (currency == 'UZS') return roundMoney(uzs);
  if (uzsPerUsd <= 0) return null;
  if (currency == 'USD') return roundMoney(uzs / uzsPerUsd);
  if (foreignPerUsd == null || foreignPerUsd <= 0) return null;
  return roundMoney(uzs / uzsPerUsd * foreignPerUsd);
}

double? convertUzsTo(String currency, double uzs, CbuRates rates) {
  final c = currency.toUpperCase();
  if (c == 'UZS') return uzs;
  final unit = rates.uzsPerUnit[c];
  if (unit == null || unit <= 0) return null;
  return uzs / unit;
}

String cardDigits(String? raw) => (raw ?? '').replaceAll(RegExp(r'\D'), '');

String formatExpenseCard(String? raw) {
  final all = cardDigits(raw);
  final digits = all.substring(0, math.min(all.length, expenseCardDigits));
  return digits.replaceAllMapped(RegExp(r'\d{4}(?=\d)'), (m) => '${m[0]} ');
}

String? expenseCardProblem(String? raw) {
  final digits = cardDigits(raw);
  if (digits.isEmpty) return 'Укажите номер карты для возмещения';
  return digits.length == expenseCardDigits
      ? null
      : 'Номер карты должен содержать $expenseCardDigits цифр';
}
