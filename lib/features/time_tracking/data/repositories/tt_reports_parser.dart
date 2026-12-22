import 'dart:convert';

import '../../domain/entities/tt_report_entry.dart';
import '../../domain/entities/tt_report_models.dart';
import 'tt_report_entry_parser.dart';

TtReportPage parseTtReportPage(String body, TtReportQuery query) {
  final decoded = jsonDecode(body);
  if (decoded is! Map) {
    return const TtReportPage(
      rows: [],
      page: 1,
      totalPages: 1,
      totalEntries: 0,
    );
  }
  final map = Map<String, Object?>.from(decoded);
  final p = _asMap(map['pagination']);
  final page = _int(p, const ['page']) ?? query.page;
  final totalPages = _int(p, const ['total_pages', 'totalPages']) ?? 1;
  final totalEntries = _int(p, const ['total_entries', 'totalEntries']) ?? 0;
  final nextPage = _int(p, const ['next_page', 'nextPage']);

  final meta = _asMap(map['meta']);
  final rawTotals =
      meta?['totals_all_groups'] ??
      meta?['totalsAllGroups'] ??
      map['totals_all_groups'] ??
      map['totalsAllGroups'] ??
      map['summary'] ??
      meta?['summary'] ??
      map['totals'] ??
      meta?['totals'];
  final totals = _parseTotals(_asMap(rawTotals));

  final rawResults = map['results'] ?? map['items'] ?? const [];
  final rows = <TtReportRow>[];
  if (rawResults is List) {
    for (final item in rawResults) {
      final r = _asMap(item);
      if (r == null) continue;
      rows.add(_parseRow(r, query.type, query.groupBy));
    }
  }

  return TtReportPage(
    rows: rows,
    page: page,
    totalPages: totalPages < 1 ? 1 : totalPages,
    totalEntries: totalEntries > 0 ? totalEntries : rows.length,
    nextPage: nextPage,
    totals: totals,
  );
}

List<TtReportFilterUser> parseTtReportFilterUsers(String body) {
  final decoded = jsonDecode(body);
  final list = decoded is List
      ? decoded
      : (decoded is Map && decoded['items'] is List)
      ? decoded['items'] as List
      : const [];
  final out = <TtReportFilterUser>[];
  for (final item in list) {
    final m = _asMap(item);
    if (m == null) continue;
    final id = _int(m, const ['id', 'authUserId', 'auth_user_id']) ?? 0;
    if (id <= 0) continue;
    final email = _str(m, const ['email']);
    final name = _str(m, const ['displayName', 'display_name', 'name']);
    out.add(
      TtReportFilterUser(
        id: id,
        displayName: name.isNotEmpty
            ? name
            : (email.isNotEmpty ? email : 'Сотрудник #$id'),
        email: email,
        initials: _str(m, const ['initials']),
      ),
    );
  }
  out.sort(
    (a, b) =>
        a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
  );
  return out;
}

TtReportTotals? _parseTotals(Map<String, Object?>? m) {
  if (m == null) return null;
  final rawByCur = m['by_currency'] ?? m['byCurrency'];
  final buckets = <TtReportCurrencyBucket>[];
  if (rawByCur is List) {
    for (final item in rawByCur) {
      final b = _asMap(item);
      if (b == null) continue;
      final cur = _str(b, const ['currency', 'code']).toUpperCase();
      if (cur.isEmpty) continue;
      buckets.add(
        TtReportCurrencyBucket(
          currency: cur,
          totalAmount: _dbl(b, const ['total_amount', 'totalAmount']) ?? 0,
          billableAmount:
              _dbl(b, const ['billable_amount', 'billableAmount', 'amount']) ??
              0,
          uninvoicedAmount:
              _dbl(b, const ['uninvoiced_amount', 'uninvoicedAmount']) ?? 0,
          uninvoicedExpenses:
              _dbl(b, const ['uninvoiced_expenses', 'uninvoicedExpenses']) ?? 0,
          budget: _dbl(b, const ['budget', 'budget_money_budget']) ?? 0,
          spent: _dbl(b, const ['spent', 'budget_money_spent']) ?? 0,
        ),
      );
    }
  }
  return TtReportTotals(
    totalHours: _dbl(m, const ['total_hours', 'totalHours']) ?? 0,
    billableHours: _dbl(m, const ['billable_hours', 'billableHours']) ?? 0,
    totalAmount: _dbl(m, const ['total_amount', 'totalAmount']) ?? 0,
    billableAmount: _dbl(m, const ['billable_amount', 'billableAmount']) ?? 0,
    uninvoicedHours:
        _dbl(m, const ['uninvoiced_hours', 'uninvoicedHours']) ?? 0,
    uninvoicedAmount:
        _dbl(m, const ['uninvoiced_amount', 'uninvoicedAmount']) ?? 0,
    uninvoicedExpenses:
        _dbl(m, const ['uninvoiced_expenses', 'uninvoicedExpenses']) ?? 0,
    byCurrency: buckets,
  );
}

TtReportRow _parseRow(
  Map<String, Object?> r,
  TtReportType type,
  TtReportGroupBy? groupBy,
) {
  final clientName = _str(r, const ['client_name', 'clientName']);
  final projectName = _str(r, const ['project_name', 'projectName']);
  final taskName = _str(r, const ['task_name', 'taskName']);
  final userName = _str(r, const [
    'user_name',
    'userName',
    'display_name',
    'displayName',
  ]);
  final catName = _str(r, const [
    'expense_category_name',
    'expenseCategoryName',
    'category_name',
    'categoryName',
  ]);
  final fallback = _str(r, const ['name']);

  String title;
  String subtitle = '';
  if (type == TtReportType.uninvoiced || type == TtReportType.projectBudget) {
    title = projectName.isNotEmpty
        ? projectName
        : (fallback.isNotEmpty ? fallback : 'Без проекта');
    subtitle = clientName;
  } else {
    switch (groupBy) {
      case TtReportGroupBy.clients:
        title = clientName.isNotEmpty ? clientName : fallback;
      case TtReportGroupBy.tasks:
        title = taskName.isNotEmpty ? taskName : fallback;
        subtitle = [
          projectName,
          clientName,
        ].where((s) => s.isNotEmpty).join(' · ');
      case TtReportGroupBy.categories:
        title = catName.isNotEmpty
            ? catName
            : (fallback.isNotEmpty ? fallback : 'Без категории');
      case TtReportGroupBy.team:
        title = userName.isNotEmpty ? userName : fallback;
      case TtReportGroupBy.projects:
      case null:
        title = projectName.isNotEmpty ? projectName : fallback;
        subtitle = clientName;
    }
  }
  if (title.isEmpty) title = '—';

  final currency = _str(r, const [
    'currency',
    'group_currency',
    'groupCurrency',
  ]).toUpperCase();

  final users = <TtReportUserBreakdown>[];
  final rawUsers = r['users'];
  if (rawUsers is List) {
    for (final item in rawUsers) {
      final u = _asMap(item);
      if (u == null) continue;
      final uname = _str(u, const [
        'user_name',
        'userName',
        'display_name',
        'displayName',
        'name',
        'email',
      ]);
      if (uname.isEmpty) continue;
      final userId = _int(u, const ['user_id', 'userId']) ?? 0;
      final ownCurrency = _str(u, const ['currency']).toUpperCase();
      final userCurrency = ownCurrency.isEmpty ? currency : ownCurrency;
      List<TtReportEntry> lines(Object? raw, {bool aggregate = false}) =>
          parseTtReportEntries(
            raw,
            row: r,
            user: u,
            userId: userId,
            userName: uname,
            currency: userCurrency,
            aggregate: aggregate,
          );
      final entries = lines(u['entries']);
      users.add(
        TtReportUserBreakdown(
          name: uname,
          userId: userId,
          entries: entries,
          projects: lines(
            u['projectBreakdown'] ?? u['project_breakdown'],
            aggregate: true,
          ),
          entriesTotal:
              _int(u, const ['entries_total', 'entriesTotal']) ??
              entries.length,
          entriesTruncated:
              u['entries_truncated'] == true || u['entriesTruncated'] == true,
          hours:
              _dbl(u, const [
                'total_hours',
                'totalHours',
                'hours',
                'uninvoiced_hours',
                'hours_logged',
              ]) ??
              0,
          billableHours:
              _dbl(u, const ['billable_hours', 'billableHours']) ?? 0,
          amount:
              _dbl(u, const [
                'billable_amount',
                'billableAmount',
                'uninvoiced_amount',
                'amount_logged',
                'amount',
              ]) ??
              0,
          totalAmount: _dbl(u, const ['total_amount', 'totalAmount']) ?? 0,
          currency: userCurrency,
        ),
      );
    }
  }

  final nestedBudget = _asMap(r['budget']);
  final budgetBy = _str(r, const ['budget_by', 'budgetBy']).isNotEmpty
      ? _str(r, const ['budget_by', 'budgetBy'])
      : 'none';
  final budget =
      (r['budget'] is Map
          ? _dbl(nestedBudget, const ['budget', 'total', 'amount'])
          : _dbl(r, const ['budget'])) ??
      0;
  final budgetSpent =
      _dbl(r, const ['budget_spent', 'budgetSpent']) ??
      _dbl(nestedBudget, const ['spent']) ??
      0;
  final budgetRemaining =
      _dbl(r, const ['budget_remaining', 'budgetRemaining']) ??
      _dbl(nestedBudget, const ['remaining']) ??
      (budget - budgetSpent);
  final hb =
      _dbl(r, const ['budget_hours_budget', 'budgetHoursBudget']) ??
      (budgetBy == 'hours' ? budget : 0);
  final hs =
      _dbl(r, const ['budget_hours_spent', 'budgetHoursSpent']) ??
      (budgetBy == 'hours' ? budgetSpent : 0);
  final mb =
      _dbl(r, const ['budget_money_budget', 'budgetMoneyBudget']) ??
      (budgetBy == 'money' ? budget : 0);
  final ms =
      _dbl(r, const ['budget_money_spent', 'budgetMoneySpent']) ??
      (budgetBy == 'money' ? budgetSpent : 0);

  return TtReportRow(
    title: title,
    subtitle: subtitle,
    projectId: _str(r, const ['project_id', 'projectId']),
    clientId: _str(r, const ['client_id', 'clientId']),
    userId: _int(r, const ['user_id', 'userId']) ?? 0,
    currency: currency,
    totalHours: _dbl(r, const ['total_hours', 'totalHours', 'hours']) ?? 0,
    billableHours: _dbl(r, const ['billable_hours', 'billableHours']) ?? 0,
    billableAmount: _dbl(r, const ['billable_amount', 'billableAmount']) ?? 0,
    totalAmount: _dbl(r, const ['total_amount', 'totalAmount']) ?? 0,
    uninvoicedHours:
        _dbl(r, const ['uninvoiced_hours', 'uninvoicedHours']) ?? 0,
    uninvoicedExpenses:
        _dbl(r, const ['uninvoiced_expenses', 'uninvoicedExpenses']) ?? 0,
    uninvoicedAmount:
        _dbl(r, const ['uninvoiced_amount', 'uninvoicedAmount']) ?? 0,
    budgetBy: budgetBy,
    budgetIsMonthly:
        r['budget_is_monthly'] == true || r['budgetIsMonthly'] == true,
    budget: budget,
    budgetSpent: budgetSpent,
    budgetRemaining: budgetRemaining,
    budgetHoursBudget: hb,
    budgetHoursSpent: hs,
    budgetMoneyBudget: mb,
    budgetMoneySpent: ms,
    progressPercent: _dbl(r, const ['progress_percent', 'progressPercent']),
    users: users,
  );
}

Map<String, Object?>? _asMap(Object? v) =>
    v is Map ? Map<String, Object?>.from(v) : null;

String _str(Map<String, Object?>? m, List<String> keys) {
  if (m == null) return '';
  for (final k in keys) {
    final v = m[k];
    if (v != null && v is! Map && v is! List) {
      final s = '$v'.trim();
      if (s.isNotEmpty) return s;
    }
  }
  return '';
}

double? _dbl(Map<String, Object?>? m, List<String> keys) {
  if (m == null) return null;
  for (final k in keys) {
    final v = m[k];
    if (v == null) continue;
    if (v is num && v.isFinite) return v.toDouble();
    final parsed = double.tryParse(
      '$v'.replaceAll(RegExp(r'\s+'), '').replaceAll(',', '.'),
    );
    if (parsed != null && parsed.isFinite) return parsed;
  }
  return null;
}

int? _int(Map<String, Object?>? m, List<String> keys) {
  final d = _dbl(m, keys);
  return d?.truncate();
}
