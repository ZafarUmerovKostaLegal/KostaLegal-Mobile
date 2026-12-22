import 'package:equatable/equatable.dart';

import 'inventory_models.dart';

const equipmentScoreMax = 10;
const _hoursPerYear = 365.25 * 24;

class EquipmentTier extends Equatable {
  const EquipmentTier({
    required this.code,
    required this.minScore,
    required this.maxScore,
    required this.fromYears,
    required this.toYears,
    required this.summary,
  });

  final String code;
  final int minScore;
  final int maxScore;
  final double fromYears;
  final double toYears;
  final String summary;

  String get range => '$minScore–$maxScore';

  @override
  List<Object?> get props => [code];
}

const equipmentTiers = [
  EquipmentTier(
    code: 'A',
    minScore: 9,
    maxScore: 10,
    fromYears: 0,
    toYears: 1,
    summary: 'Новая техника (до 1 года)',
  ),
  EquipmentTier(
    code: 'B',
    minScore: 7,
    maxScore: 8,
    fromYears: 1,
    toYears: 2,
    summary: 'Актуальная (1–2 года)',
  ),
  EquipmentTier(
    code: 'C',
    minScore: 5,
    maxScore: 6,
    fromYears: 2,
    toYears: 4,
    summary: 'Рабочая (2–4 года)',
  ),
  EquipmentTier(
    code: 'D',
    minScore: 3,
    maxScore: 4,
    fromYears: 4,
    toYears: 6,
    summary: 'Устаревающая (4–6 лет)',
  ),
  EquipmentTier(
    code: 'E',
    minScore: 1,
    maxScore: 2,
    fromYears: 6,
    toYears: double.infinity,
    summary: 'К списанию (6+ лет)',
  ),
];

class EquipmentScore extends Equatable {
  const EquipmentScore({
    required this.score,
    required this.tier,
    required this.exact,
  });

  final int score;
  final EquipmentTier tier;
  final bool exact;

  String get short => '$score/$equipmentScoreMax';

  @override
  List<Object?> get props => [score, tier, exact];
}

EquipmentTier? equipmentTierByCode(String? code) {
  final raw = code?.trim().toUpperCase() ?? '';
  return equipmentTiers.where((t) => t.code == raw).firstOrNull;
}

double? equipmentAgeYears(DateTime? purchaseDate, [DateTime? now]) {
  if (purchaseDate == null) return null;
  final age = (now ?? DateTime.now()).difference(purchaseDate);
  return age.isNegative ? 0 : age.inMinutes / 60 / _hoursPerYear;
}

int equipmentScoreFromAge(double years) {
  final age = years < 0 ? 0.0 : years;
  for (final tier in equipmentTiers) {
    if (age >= tier.toYears) continue;
    final half = tier.toYears.isFinite
        ? (tier.fromYears + tier.toYears) / 2
        : tier.fromYears + 2;
    return age < half ? tier.maxScore : tier.minScore;
  }
  return 1;
}

EquipmentTier equipmentScoreTier(int score) => equipmentTiers.firstWhere(
  (t) => score >= t.minScore && score <= t.maxScore,
  orElse: () => equipmentTiers.last,
);

EquipmentScore? resolveEquipmentScore(
  String? equipmentClass,
  DateTime? purchaseDate, [
  DateTime? now,
]) {
  final years = equipmentAgeYears(purchaseDate, now);
  if (years != null) {
    final score = equipmentScoreFromAge(years);
    return EquipmentScore(
      score: score,
      tier: equipmentScoreTier(score),
      exact: true,
    );
  }
  final tier = equipmentTierByCode(equipmentClass);
  return tier == null
      ? null
      : EquipmentScore(score: tier.maxScore, tier: tier, exact: false);
}

extension InventoryItemScore on InventoryItem {
  EquipmentScore? score([DateTime? now]) =>
      resolveEquipmentScore(equipmentClass, purchaseDate, now);
}

enum ScoreSort { desc, asc }

int compareByScore(
  InventoryItem a,
  InventoryItem b,
  ScoreSort order, [
  DateTime? now,
]) {
  final sa = a.score(now)?.score;
  final sb = b.score(now)?.score;
  if (sa == null && sb == null) return 0;
  if (sa == null) return 1;
  if (sb == null) return -1;
  return order == ScoreSort.asc ? sa - sb : sb - sa;
}
