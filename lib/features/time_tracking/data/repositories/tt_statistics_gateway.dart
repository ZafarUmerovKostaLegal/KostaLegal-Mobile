import 'dart:convert';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/tt_statistics.dart';
import '../../domain/repositories/tt_statistics_repository.dart';

const _base = '/api/v1/time-tracking/statistics/labor';
const _slow = Duration(seconds: 65);
const _pageSize = 200;

typedef _Json = Map<String, dynamic>;

_Json _map(Object? raw) => raw is Map ? Map<String, dynamic>.from(raw) : {};

List<_Json> _rows(Object? raw) => [
  if (raw is List)
    for (final row in raw)
      if (row is Map) Map<String, dynamic>.from(row),
];

String _text(Object? value) => value == null ? '' : '$value'.trim();

double _number(Object? value) {
  final number = value is num ? value.toDouble() : double.tryParse('$value');
  return number == null || !number.isFinite ? 0 : number;
}

String _currency(Object? value) {
  final text = _text(value).toUpperCase();
  return text.isEmpty ? 'USD' : text;
}

List<StatsSubject> _subjects(Object? raw) => [
  for (final row in _rows(raw))
    if (_text(row['id']) case final id when id.isNotEmpty)
      StatsSubject(
        id: id,
        name: switch ((_text(row['name']), _text(row['email']))) {
          ('', '') => id,
          ('', final email) => email,
          (final name, _) => name,
        },
        note: _text(row['email']),
      ),
];

List<StatsShare> _shares(Object? raw) => [
  for (final row in _rows(raw))
    StatsShare(
      name: _text(row['name']),
      billableHours: _number(row['billable_hours']),
      nonBillableHours: _number(row['non_billable_hours']),
    ),
];

StatsReport parseStatsReport(Object? raw) {
  final body = _map(raw);
  final kpi = _map(body['kpi']);
  final charts = _map(body['charts']);
  final detail = _map(body['detail']);
  return StatsReport(
    summary: StatsSummary(
      hours: _number(kpi['total_hours']),
      billableHours: _number(kpi['billable_hours']),
      amount: _number(kpi['billable_amount']),
      currency: _currency(kpi['billable_currency'] ?? kpi['paid_currency']),
      paid: _number(kpi['paid_amount']),
      paidCurrency: _currency(kpi['paid_currency']),
      paidPerHour: _number(kpi['rate_per_hour']),
      packageFees: _number(kpi['package_fees']),
      money: kpi['by_currency'] is! List
          ? null
          : [
              for (final row in _rows(kpi['by_currency']))
                StatsMoney(
                  _currency(row['currency']),
                  _number(row['billable_amount']),
                  _number(row['paid_amount']),
                ),
            ],
    ),
    days: [
      for (final row in _rows(charts['hours_by_day']))
        if (DateTime.tryParse(_text(row['date'])) case final date?)
          StatsDay(
            date: DateTime(date.year, date.month, date.day),
            hours: _number(row['total_hours']),
            billableHours: _number(row['billable_hours']),
          ),
    ],
    people: _shares(charts['by_users']),
    projects: _shares(charts['by_projects']),
    clients: _shares(charts['by_clients']),
    rows: [
      for (final row in _rows(detail['rows']))
        StatsRow(
          person: _text(row['lawyer_name']),
          project: _text(row['project_name']),
          client: _text(row['client_name']),
          task: _text(row['task_name']),
          team: _text(row['team_name']),
          partner: _text(row['partner_name']),
          period: _text(row['period_label']),
          hours: _number(row['hours']),
          amount: _number(row['billable_amount']),
          paid: _number(row['payment']),
          currency: _currency(row['currency']),
          paymentCurrency: _text(row['payment_currency']).toUpperCase(),
        ),
    ],
    total: _number(detail['total']).toInt(),
  );
}

class TtStatisticsGateway implements TtStatisticsRepository {
  TtStatisticsGateway(this._api);

  final ApiClient _api;

  Future<_Json> _get(String path, [Map<String, String>? query]) async {
    final response = await _api.get(
      path,
      queryParameters: query,
      timeout: _slow,
    );
    try {
      return _map(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      throw const ServerException('Сервер прислал непонятный ответ');
    }
  }

  @override
  Future<({List<StatsSubject> teams, List<StatsSubject> people})>
  subjects() async {
    final body = await _get('$_base/meta');
    return (
      teams: _subjects(body['teams']),
      people: _subjects(body['lawyers']),
    );
  }

  @override
  Future<StatsReport> report({
    required StatsKind kind,
    required String subjectId,
    required String from,
    required String to,
    int page = 1,
  }) async => parseStatsReport(
    await _get(_base, {
      'date_from': from,
      'date_to': to,
      switch (kind) {
        StatsKind.project => 'project_id',
        StatsKind.team => 'team_id',
        StatsKind.person => 'lawyer_id',
      }: subjectId,
      'sort': 'hours',
      'sort_dir': 'desc',
      'page': '$page',
      'per_page': '$_pageSize',
    }),
  );
}
