import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../../time_tracking/data/models/time_entry_model.dart';
import '../../time_tracking/domain/entities/time_entry.dart';
import '../domain/admin_logic.dart';
import '../domain/admin_models.dart';
import '../domain/admin_repository.dart';
import 'admin_parsers.dart';

const _users = '/api/v1/users';
const _tt = '/api/v1/time-tracking';
const _ttUsers = '$_tt/users';
const _serverProblems = {
  'Auth service error': 'Сервис пользователей отклонил изменение',
  'Auth service unavailable': 'Сервис пользователей временно недоступен',
  'Time tracking service error': 'Сервис учёта времени отклонил изменение',
  'Time tracking service unavailable':
      'Сервис учёта времени временно недоступен',
};

class AdminRepositoryImpl implements AdminRepository {
  AdminRepositoryImpl({
    required ApiClient apiClient,
    DateTime Function() now = DateTime.now,
  }) : _api = apiClient,
       _now = now;

  final ApiClient _api;
  final DateTime Function() _now;

  Future<http.Response> _call(Future<http.Response> request) async {
    try {
      return await request;
    } on ServerException catch (e) {
      for (final MapEntry(:key, :value) in _serverProblems.entries) {
        if (e.message.contains(key)) throw ServerException(value);
      }
      rethrow;
    }
  }

  Object? _decode(http.Response response) {
    final body = utf8.decode(response.bodyBytes);
    return body.trim().isEmpty ? null : jsonDecode(body);
  }

  Future<Object?> _json(Future<http.Response> request) async =>
      _decode(await _call(request));

  AdminUser _require(AdminUser? user) =>
      user ?? (throw const ServerException('Сервер не вернул сотрудника'));

  @override
  Future<AdminUsersPage> users(
    AdminUsersFilter filter, {
    required int skip,
    required int limit,
  }) async {
    final query = filter.query.trim();
    return parseUsersPage(
      await _json(
        _api.get(
          _users,
          queryParameters: {
            'include_archived': '${filter.includeArchived}',
            'skip': '$skip',
            'limit': '$limit',
            if (query.isNotEmpty) 'q': query,
            'role': ?filter.role,
          },
        ),
      ),
    );
  }

  @override
  Future<List<String>> positions() async =>
      parsePositions(await _json(_api.get('/api/v1/positions')));

  Future<void> _patchUser(int id, String action, Map<String, dynamic> body) =>
      _call(_api.patch('$_users/$id/$action', body: body));

  @override
  Future<void> setRole(int userId, String role) =>
      _patchUser(userId, 'role', {'role': role});

  @override
  Future<void> setTimeTrackingRole(int userId, TimeTrackingRole role) =>
      _patchUser(userId, 'time-tracking-role', {
        'time_tracking_role': role.apiValue,
      });

  @override
  Future<void> setPosition(int userId, String? position) =>
      _patchUser(userId, 'position', {'position': position});

  @override
  Future<void> setBlocked(int userId, bool blocked) =>
      _patchUser(userId, 'block', {'is_blocked': blocked});

  @override
  Future<void> setArchived(int userId, bool archived) =>
      _patchUser(userId, 'archive', {'is_archived': archived});

  @override
  Future<AdminUser> user(int userId) async {
    if (userId < manualUserIdFloor) {
      try {
        return _require(
          parseAdminUser(await _json(_api.get('$_users/$userId'))),
        );
      } on ServerException {
        return _timeTrackingUser(userId);
      }
    }
    return _timeTrackingUser(userId);
  }

  Future<AdminUser> _timeTrackingUser(int userId) async => _require(
    parseTimeTrackingUser(await _json(_api.get('$_ttUsers/$userId'))),
  );

  @override
  Future<AdminUser> setInitials(int userId, String initials) async => _require(
    parseAdminUser(
      await _json(
        _api.patch(
          '$_users/$userId/initials',
          body: {'initials': initials.isEmpty ? null : initials},
        ),
      ),
    ),
  );

  @override
  Future<void> setManualArchived(AdminUser user, bool archived) => _call(
    _api.patch(
      '$_ttUsers/${user.id}/lifecycle-flags',
      body: {'isArchived': archived, 'isBlocked': user.blocked},
    ),
  );

  @override
  Future<void> syncUser(AdminUser user, {double? weeklyCapacity}) {
    final capacity = weeklyCapacity ?? user.weeklyCapacity;
    return _call(
      _api.post(
        _ttUsers,
        body: {
          'auth_user_id': user.id,
          'email': user.email,
          'display_name': user.name.isEmpty ? null : user.name,
          'picture': user.picture,
          'role': user.ttRole.apiValue ?? '',
          'is_blocked': user.blocked,
          'is_archived': user.archived,
          'weekly_capacity_hours': ?capacity,
        },
      ),
    );
  }

  String _rates(int userId) => '$_ttUsers/$userId/hourly-rates';

  String _rate(int userId, String rateId) =>
      '${_rates(userId)}/${Uri.encodeComponent(rateId)}';

  @override
  Future<List<UserRate>> billableRates(int userId) async => parseRates(
    await _json(
      _api.get(_rates(userId), queryParameters: const {'kind': 'billable'}),
    ),
    RateKind.billable,
  );

  @override
  Future<List<UserRate>?> costRates(int userId) async {
    final response = await _call(
      _api.get(
        _rates(userId),
        queryParameters: const {'kind': 'cost'},
        allowErrorStatuses: const {403},
      ),
    );
    return response.statusCode == 403
        ? null
        : parseRates(_decode(response), RateKind.cost);
  }

  Map<String, dynamic> _rateFields(RateDraft draft) => {
    'amount': formatNumber(draft.amount),
    'currency': draft.currency,
    'validFrom': draft.from,
    'validTo': draft.to,
  };

  @override
  Future<void> createRate(int userId, RateDraft draft) => _call(
    _api.post(
      _rates(userId),
      body: {
        'rateKind': draft.kind.name,
        ..._rateFields(draft),
        'appliesToProjectId': ?draft.projectId,
      },
    ),
  );

  @override
  Future<void> updateRate(int userId, String rateId, RateDraft draft) =>
      _call(_api.patch(_rate(userId, rateId), body: _rateFields(draft)));

  @override
  Future<void> setRateEnd(int userId, String rateId, String? to) =>
      _call(_api.patch(_rate(userId, rateId), body: {'validTo': to}));

  @override
  Future<String?> changeRateFrom(
    int userId,
    RateDraft draft, {
    required String? sourceRateId,
  }) async => parseChangedRateId(
    await _json(
      _api.post(
        '${_rates(userId)}/change-from',
        body: {
          'rateKind': draft.kind.name,
          'effectiveFrom': draft.from,
          'amount': formatNumber(draft.amount),
          'currency': draft.currency,
          'appliesToProjectId': ?draft.projectId,
          'sourceRateId': ?sourceRateId,
        },
      ),
    ),
  );

  @override
  Future<void> deleteRate(int userId, String rateId) =>
      _call(_api.delete(_rate(userId, rateId)));

  @override
  Future<List<AdminProject>> projects() async {
    final [clients, projects] = await Future.wait([
      _json(
        _api.get(
          '$_tt/clients',
          queryParameters: const {'includeArchived': 'true'},
        ),
      ),
      _json(
        _api.get(
          '$_tt/projects',
          queryParameters: const {
            'includeArchived': 'true',
            'includeBudgetMetrics': 'false',
          },
          timeout: const Duration(seconds: 40),
        ),
      ),
    ]);
    return parseProjects(projects, parseClientNames(clients), now: _now());
  }

  @override
  Future<List<AdminPartner>> partners() async =>
      parsePartners(await _json(_api.get('$_users/partners')));

  String _access(int userId) => '$_ttUsers/$userId/project-access';

  @override
  Future<List<String>> projectAccess(int userId) async =>
      parseProjectAccess(await _json(_api.get(_access(userId))));

  @override
  Future<void> setProjectAccess(int userId, List<String> projectIds) async {
    try {
      await _call(_api.put(_access(userId), body: {'projectIds': projectIds}));
    } on ServerException catch (e) {
      throw ServerException(projectAccessError(e.message));
    }
  }

  @override
  Future<bool> canTransferWithoutAccess(int userId) async =>
      parseTransferFlag(await _json(_api.get('$_ttUsers/$userId')));

  @override
  Future<void> setTransferWithoutAccess(int userId, bool enabled) => _call(
    _api.patch(
      '$_ttUsers/$userId/transfer-without-project-access',
      body: {'enabled': enabled},
    ),
  );

  @override
  Future<Map<String, double>> projectHours(
    int userId,
    String from,
    String to,
  ) async {
    final total = <String, double>{};
    int? page = 1;
    while (page != null) {
      final result = parseProjectHours(
        await _json(
          _api.get(
            '$_tt/reports/time/projects',
            queryParameters: {
              'dateFrom': from,
              'dateTo': to,
              'from': from,
              'to': to,
              'user_id': '$userId',
              'page': '$page',
              'per_page': '500',
            },
            timeout: const Duration(seconds: 60),
          ),
        ),
        page,
      );
      result.hours.forEach((id, hours) => total[id] = (total[id] ?? 0) + hours);
      page = result.nextPage;
    }
    return total;
  }

  @override
  Future<List<TimeEntry>> projectEntries(
    int userId,
    String projectId,
    String from,
    String to,
  ) async {
    final rows = parseEntryRows(
      await _json(
        _api.get(
          '$_ttUsers/$userId/time-entries',
          queryParameters: {'from': from, 'to': to},
          timeout: const Duration(seconds: 40),
        ),
      ),
    );
    return [
      for (final row in rows)
        if (TimeEntryModel.fromJson(row).toEntity() case final entry
            when entry.projectId == projectId && !entry.isVoided)
          entry,
    ]..sort((a, b) => b.workDate.compareTo(a.workDate));
  }

  @override
  Future<Uint8List> photo(String url) async =>
      (await _call(_api.getBinary(photoRequestPath(url)))).bodyBytes;
}
