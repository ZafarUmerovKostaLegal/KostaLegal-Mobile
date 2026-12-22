import '../../../core/auth/org_roles.dart';
import '../../auth/domain/entities/user.dart';
import 'entities/tt_catalog.dart';
import 'entities/tt_partner_confirmation.dart';
import 'entities/tt_report_entry.dart';
import 'entities/tt_report_models.dart';
import 'entities/time_entry.dart';
import 'timesheet_description.dart';
import 'tt_access.dart';
import 'tt_report_period.dart';
import 'weekly_reporting_lock.dart';

const ttScopePalette = [
  '#FFF2CC',
  '#FFE599',
  '#FCE4D6',
  '#F4CCCC',
  '#EAD1DC',
  '#D9EAD3',
  '#B6D7A8',
  '#D0E0E3',
  '#CFE2F3',
  '#9FC5E8',
  '#D9D2E9',
  '#B4A7D6',
  '#D9D9D9',
  '#B7B7B7',
  '#E6B8AF',
  '#B9A979',
];

enum TtRowBadge { none, confirmed, invoiced }

enum TtReviewStage { none, partial, sent, needsMySignature, signed, confirmed }

String ttEntryNote(String raw, String taskName) {
  final text = raw.trim();
  final task = taskName.trim();
  if (text.isEmpty || text == task) return '';
  final parsed = TimesheetDescription.parse(text);
  return parsed.notes.isNotEmpty && parsed.task == task ? parsed.notes : text;
}

bool canViewAllReviewReports(User? user) {
  if (user == null || !canViewTimeTrackingReports(user)) return false;
  return hasFullTimeTrackingTabs(user) ||
      canManageTimeTrackingSettings(user) ||
      canAccessAdminOnlyModules(user.role);
}

bool canManageConfirmation(TtPartnerConfirmation item, User? user) =>
    user != null &&
    (item.submittedBy == user.id ||
        canManageTimeManagerClients(user.role, user.position));

bool canSignConfirmation(TtPartnerConfirmation item, User? user) =>
    user != null && item.pendingPartnerIds.contains(user.id);

bool canRevokeSignature(
  TtPartnerConfirmation item,
  int partnerId,
  User? user,
) =>
    item.invoiceId.isEmpty &&
    (canManageConfirmation(item, user) || partnerId == user?.id);

bool ttRangesOverlap(String a1, String a2, String b1, String b2) =>
    a1.isNotEmpty &&
    a2.isNotEmpty &&
    b1.isNotEmpty &&
    b2.isNotEmpty &&
    a1.compareTo(b2) <= 0 &&
    b1.compareTo(a2) <= 0;

TtRowBadge ttProjectBadge({
  required String projectId,
  required String from,
  required String to,
  required Iterable<TtPartnerConfirmation> confirmed,
}) {
  var badge = TtRowBadge.none;
  if (projectId.isEmpty) return badge;
  for (final c in confirmed) {
    if (c.projectId != projectId || !c.isFullyConfirmed) continue;
    if (!ttRangesOverlap(c.dateFrom, c.dateTo, from, to)) continue;
    if (c.invoiceId.isNotEmpty) return TtRowBadge.invoiced;
    badge = TtRowBadge.confirmed;
  }
  return badge;
}

TtPartnerConfirmation? ttFindReview({
  required String projectId,
  required String from,
  required String to,
  required Iterable<TtPartnerConfirmation> items,
}) {
  for (final item in items) {
    if (item.projectId == projectId &&
        item.dateFrom == from &&
        item.dateTo == to) {
      return item;
    }
  }
  return null;
}

TtReviewStage ttReviewStage(TtPartnerConfirmation? item, User? user) {
  if (item == null) return TtReviewStage.none;
  if (item.isFullyConfirmed) return TtReviewStage.confirmed;
  if (user != null) {
    if (item.signatureOf(user.id) != null) return TtReviewStage.signed;
    if (canSignConfirmation(item, user)) return TtReviewStage.needsMySignature;
  }
  return item.signatures.isEmpty ? TtReviewStage.sent : TtReviewStage.partial;
}

String ttReviewStageLabel(TtReviewStage stage) => switch (stage) {
  TtReviewStage.none => 'Не отправлен',
  TtReviewStage.sent => 'На проверке',
  TtReviewStage.partial => 'Ждёт партнёров',
  TtReviewStage.needsMySignature => 'Нужна ваша подпись',
  TtReviewStage.signed => 'Вы подписали',
  TtReviewStage.confirmed => 'Подтверждён',
};

({String from, String to, String archiveBefore}) ttYearToDate(DateTime today) {
  final start = '${today.year.toString().padLeft(4, '0')}-01-01';
  return (from: start, to: ttIsoDate(today), archiveBefore: start);
}

String ttInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first
        .substring(0, parts.first.length > 1 ? 2 : 1)
        .toUpperCase();
  }
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

List<TtPartnerConfirmation> ttFilterConfirmations(
  List<TtPartnerConfirmation> items, {
  String query = '',
  int? partnerId,
}) {
  final q = query.trim().toLowerCase();
  return [
    for (final item in items)
      if ((partnerId == null || item.partnerIds.contains(partnerId)) &&
          (q.isEmpty ||
              [
                item.displayTitle,
                item.title,
                item.clientName,
                item.dateFrom,
                item.dateTo,
                ttFormatShortIso(item.dateFrom, withYear: true),
                ttFormatShortIso(item.dateTo, withYear: true),
                item.lastComment?.text ?? '',
              ].join(' ').toLowerCase().contains(q)))
        item,
  ];
}

List<int> ttTeamMemberIds(List<TtTeam> teams, String teamId) {
  for (final team in teams) {
    if (team.id != teamId) continue;
    return {
      if (team.partnerAuthUserId > 0) team.partnerAuthUserId,
      ...team.memberAuthUserIds.where((id) => id > 0),
    }.toList()..sort();
  }
  return const [];
}

List<int> ttEffectiveUserIds(List<int> selected, List<int> team) {
  if (team.isEmpty) return selected;
  final picked = selected.where(team.contains).toList();
  return picked.isEmpty ? team : picked;
}

List<TtReportEntry> ttFlattenEntries(List<TtReportRow> rows) => [
  for (final row in rows)
    for (final user in row.users)
      ...user.projects.isNotEmpty ? user.projects : user.entries,
];

bool ttHasTruncatedEntries(List<TtReportRow> rows) =>
    rows.any((r) => r.users.any((u) => u.entriesTruncated));

Set<String> ttDuplicateKeys(List<TtReportEntry> entries) {
  final groups = <String, List<String>>{};
  for (final e in entries) {
    if (e.isAggregate || e.isVoided || e.workDate.isEmpty) continue;
    final print = [
      e.projectId,
      e.authUserId,
      e.workDate,
      e.taskId.isEmpty ? e.taskName.toLowerCase() : e.taskId,
      e.note.toLowerCase().replaceAll(RegExp(r'[\s\p{P}]+', unicode: true), ''),
      e.hours.toStringAsFixed(4),
      e.amount.toStringAsFixed(2),
    ].join('|');
    groups.putIfAbsent(print, () => []).add(e.key);
  }
  return {
    for (final keys in groups.values)
      if (keys.length > 1) ...keys,
  };
}

List<TtReportEntry> ttSortEntries(List<TtReportEntry> entries) =>
    [...entries]..sort((a, b) {
      final byDate = a.workDate.compareTo(b.workDate);
      if (byDate != 0) return byDate;
      final byTime = a.recordedAt.compareTo(b.recordedAt);
      return byTime != 0 ? byTime : a.employeeName.compareTo(b.employeeName);
    });

class TtEntryTotals {
  const TtEntryTotals({
    this.count = 0,
    this.hours = 0,
    this.billableHours = 0,
    this.amounts = const {},
  });

  factory TtEntryTotals.of(Iterable<TtReportEntry> entries) {
    var count = 0;
    var hours = 0.0;
    var billable = 0.0;
    final amounts = <String, double>{};
    for (final e in entries) {
      if (e.isVoided) continue;
      count++;
      hours += e.hours;
      if (!e.isBillable) continue;
      billable += e.billableHours;
      if (e.amount > 0) {
        amounts[e.currency] = (amounts[e.currency] ?? 0) + e.amount;
      }
    }
    return TtEntryTotals(
      count: count,
      hours: hours,
      billableHours: billable,
      amounts: amounts,
    );
  }

  final int count;
  final double hours;
  final double billableHours;
  final Map<String, double> amounts;
}

String? ttEntryLockReason(TtReportEntry entry, User? user, {DateTime? now}) {
  if (user == null || entry.isAggregate || entry.id.isEmpty) {
    return 'Сводную строку нельзя изменить';
  }
  if (entry.isVoided) return 'Запись снята с учёта';
  if (canOverrideWeeklyLock(user)) return null;
  if (entry.authUserId != user.id) {
    return 'Чужие записи меняет менеджер или партнёр';
  }
  return WeeklyReportingLock.isWorkDateInClosedReportingPeriod(
        entry.workDate,
        now,
      )
      ? 'Неделя закрыта. Обратитесь к менеджеру'
      : null;
}

TimeEntry ttEntryToTimeEntry(TtReportEntry entry) => TimeEntry(
  id: entry.id,
  authUserId: entry.authUserId,
  workDate: entry.workDate,
  durationSeconds: entry.durationSeconds,
  isBillable: entry.isBillable,
  projectId: entry.projectId,
  projectName: entry.projectName,
  clientId: entry.clientId,
  clientName: entry.clientName,
  taskId: entry.taskId.isEmpty ? null : entry.taskId,
  description: TimesheetDescription.build(entry.taskName, entry.note),
);
