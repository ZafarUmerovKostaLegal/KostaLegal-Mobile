import 'dart:convert';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/entities/tt_catalog.dart';
import '../models/time_entry_model.dart';

abstract class TimeEntriesRemoteDataSource {
  Future<List<TimeEntryModel>> listEntries({
    required int authUserId,
    required String from,
    required String to,
  });

  Future<TimeEntryModel> createEntry({
    required int authUserId,
    required CreateTimeEntryParams params,
  });

  Future<TimeEntryModel> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  });

  Future<void> deleteEntry({required int authUserId, required String entryId});

  Future<List<String>> fetchProjectAccessIds(int authUserId);

  Future<List<TimesheetProjectOption>> listProjectsForExpenses({
    bool includeArchived = false,
  });

  Future<List<TtTask>> listProjectTasks({
    required String clientId,
    required String projectId,
  });

  Future<WeeklySubmission> submitWeekly({
    required int authUserId,
    String? workDate,
  });

  Future<List<WeeklySubmission>> listWeeklySubmissions({
    required int authUserId,
    String? from,
    String? to,
  });

  Future<DateTime?> grantEditUnlock({
    required int authUserId,
    required String workDate,
  });
}

class TimeEntriesRemoteDataSourceImpl implements TimeEntriesRemoteDataSource {
  TimeEntriesRemoteDataSourceImpl({required ApiClient apiClient})
    : _api = apiClient;

  final ApiClient _api;
  static const _tt = '/api/v1/time-tracking';
  bool _useAliasEntriesEndpoint = false;

  String _base(int userId) => '$_tt/users/$userId/time-entries';

  @override
  Future<List<TimeEntryModel>> listEntries({
    required int authUserId,
    required String from,
    required String to,
  }) async {
    final qs = 'from=$from&to=$to';
    if (_useAliasEntriesEndpoint) {
      final alias = await _api.get(
        '/api/v1/users/$authUserId/time-entries?$qs',
      );
      return _parseList(alias.body);
    }
    final primary = await _api.get(
      '${_base(authUserId)}?$qs',
      allowErrorStatuses: {404},
    );
    if (primary.statusCode == 404) {
      _useAliasEntriesEndpoint = true;
      final alias = await _api.get(
        '/api/v1/users/$authUserId/time-entries?$qs',
      );
      return _parseList(alias.body);
    }
    return _parseList(primary.body);
  }

  @override
  Future<TimeEntryModel> createEntry({
    required int authUserId,
    required CreateTimeEntryParams params,
  }) async {
    final body = <String, dynamic>{
      'workDate': params.workDate,
      'durationSeconds': params.durationSeconds,
      'isBillable': params.isBillable,
    };
    if (params.projectId != null && params.projectId!.isNotEmpty) {
      body['projectId'] = params.projectId;
    }
    if (params.taskId != null && params.taskId!.isNotEmpty) {
      body['taskId'] = params.taskId;
    }
    if (params.description != null) {
      body['description'] = params.description;
    }

    final res = await _api.post(_base(authUserId), body: body);
    return _parseOne(res.body);
  }

  @override
  Future<TimeEntryModel> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  }) async {
    final body = <String, dynamic>{};
    if (params.workDate != null) body['workDate'] = params.workDate;
    if (params.durationSeconds != null && params.durationSeconds! >= 1) {
      body['durationSeconds'] = params.durationSeconds;
    }
    if (params.isBillable != null) body['isBillable'] = params.isBillable;
    if (params.projectId != null) body['projectId'] = params.projectId;
    if (params.taskId != null) body['taskId'] = params.taskId;
    if (params.description != null) body['description'] = params.description;

    final res = await _api.patch(
      '${_base(authUserId)}/${Uri.encodeComponent(params.entryId)}',
      body: body,
    );
    return _parseOne(res.body);
  }

  @override
  Future<void> deleteEntry({
    required int authUserId,
    required String entryId,
  }) async {
    await _api.delete('${_base(authUserId)}/${Uri.encodeComponent(entryId)}');
  }

  @override
  Future<List<String>> fetchProjectAccessIds(int authUserId) async {
    final res = await _api.get('$_tt/users/$authUserId/project-access');
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) return const [];
    final map = Map<String, dynamic>.from(decoded);
    final ids = map['projectIds'] ?? map['project_ids'];
    if (ids is! List) return const [];
    return ids
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  @override
  Future<List<TimesheetProjectOption>> listProjectsForExpenses({
    bool includeArchived = false,
  }) async {
    final qs = includeArchived ? '?includeArchived=true' : '';
    final res = await _api.get('$_tt/projects-for-expenses$qs');
    final decoded = jsonDecode(res.body);
    final list = decoded is List
        ? decoded
        : (decoded is Map && decoded['items'] is List)
        ? decoded['items'] as List
        : const [];
    final out = <TimesheetProjectOption>[];
    for (final item in list) {
      if (item is! Map) continue;
      final m = Map<String, dynamic>.from(item);
      final id = _str(m, const ['id']) ?? '';
      if (id.isEmpty) continue;
      final archived = m['isArchived'] == true || m['is_archived'] == true;
      final paused = m['isPaused'] == true || m['is_paused'] == true;
      if (!includeArchived && (archived || paused)) continue;
      final nestedClient = m['client'] is Map
          ? Map<String, dynamic>.from(m['client'] as Map)
          : null;
      out.add(
        TimesheetProjectOption(
          id: id,
          name: _str(m, const ['name']) ?? '—',
          clientName:
              _str(m, const ['clientName', 'client_name']) ??
              (nestedClient == null
                  ? ''
                  : (_str(nestedClient, const [
                          'name',
                          'clientName',
                          'client_name',
                        ]) ??
                        '')),
          clientId:
              _str(m, const ['clientId', 'client_id']) ??
              (nestedClient == null
                  ? ''
                  : (_str(nestedClient, const [
                          'id',
                          'clientId',
                          'client_id',
                        ]) ??
                        '')),
          currency:
              _str(m, const [
                'currency',
                'projectCurrency',
                'project_currency',
              ]) ??
              'USD',
          isArchived: archived,
          isPaused: paused,
          isClosed: archived || paused,
        ),
      );
    }
    out.sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return out;
  }

  @override
  Future<List<TtTask>> listProjectTasks({
    required String clientId,
    required String projectId,
  }) async {
    final cid = Uri.encodeComponent(clientId.trim());
    final pid = Uri.encodeComponent(projectId.trim());
    final res = await _api.get('$_tt/clients/$cid/projects/$pid/tasks');
    final raw = jsonDecode(res.body);
    final list = raw is List
        ? raw
        : (raw is Map && raw['items'] is List)
        ? raw['items'] as List
        : const [];
    return list
        .whereType<Map>()
        .map((e) => _parseProjectTask(Map<String, dynamic>.from(e), projectId))
        .where((t) => t.id.isNotEmpty && t.name.trim().isNotEmpty)
        .toList();
  }

  static TtTask _parseProjectTask(Map<String, dynamic> m, String projectId) {
    final modeRaw = (_str(m, const ['billingMode', 'billing_mode']) ?? 'hourly')
        .toLowerCase();
    final flat =
        modeRaw == 'flat_fee' ||
        modeRaw == 'flat' ||
        modeRaw == 'fixed' ||
        modeRaw == 'fixed_fee';
    return TtTask(
      id: _str(m, const ['id']) ?? '',
      projectId: _str(m, const ['projectId', 'project_id']) ?? projectId,
      name: _str(m, const ['name']) ?? '',
      billableByDefault:
          m['billableByDefault'] == true || m['billable_by_default'] == true,
      billingMode: flat ? 'flat_fee' : 'hourly',
      defaultBillableRate: _num(
        m['defaultBillableRate'] ?? m['default_billable_rate'],
      ),
      flatFeeAmount: _num(m['flatFeeAmount'] ?? m['flat_fee_amount']),
      flatFeeCurrency: _str(m, const ['flatFeeCurrency', 'flat_fee_currency']),
    );
  }

  static num? _num(dynamic value) {
    if (value == null || value == '') return null;
    if (value is num) return value;
    return num.tryParse(value.toString().trim());
  }

  @override
  Future<WeeklySubmission> submitWeekly({
    required int authUserId,
    String? workDate,
  }) async {
    final body = <String, dynamic>{};
    if (workDate != null && workDate.trim().isNotEmpty) {
      body['workDate'] = workDate.trim().substring(0, 10);
    }
    final res = await _api.post(
      '$_tt/users/$authUserId/weekly-submissions',
      body: body,
    );
    return _parseSubmission(res.body, authUserId);
  }

  @override
  Future<List<WeeklySubmission>> listWeeklySubmissions({
    required int authUserId,
    String? from,
    String? to,
  }) async {
    final qs = <String>[];
    if (from != null && from.isNotEmpty) qs.add('from=$from');
    if (to != null && to.isNotEmpty) qs.add('to=$to');
    final suffix = qs.isEmpty ? '' : '?${qs.join('&')}';
    final res = await _api.get(
      '$_tt/users/$authUserId/weekly-submissions$suffix',
    );
    final decoded = jsonDecode(res.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map(
          (e) => _parseSubmissionMap(Map<String, dynamic>.from(e), authUserId),
        )
        .toList();
  }

  @override
  Future<DateTime?> grantEditUnlock({
    required int authUserId,
    required String workDate,
  }) async {
    final path = '$_tt/users/$authUserId/time-entry-edit-unlock';
    var res = await _api.post(
      path,
      body: {'workDate': workDate},
      allowErrorStatuses: {404},
    );
    if (res.statusCode == 404) {
      res = await _api.post(
        '/api/v1/users/$authUserId/time-entry-edit-unlock',
        body: {'workDate': workDate},
      );
    }
    final body = jsonDecode(res.body);
    return body is Map
        ? DateTime.tryParse('${body['expiresAt'] ?? body['expires_at'] ?? ''}')
        : null;
  }

  WeeklySubmission _parseSubmission(String body, int authUserId) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw const ServerException('Некорректный ответ сдачи недели');
    }
    return _parseSubmissionMap(Map<String, dynamic>.from(decoded), authUserId);
  }

  WeeklySubmission _parseSubmissionMap(Map<String, dynamic> m, int authUserId) {
    return WeeklySubmission(
      authUserId:
          (m['authUserId'] as num?)?.toInt() ??
          (m['auth_user_id'] as num?)?.toInt() ??
          authUserId,
      weekStart: _str(m, const ['weekStart', 'week_start']) ?? '',
      weekEnd: _str(m, const ['weekEnd', 'week_end']) ?? '',
      status: _str(m, const ['status']) ?? 'submitted',
      created: m['created'] == true,
    );
  }

  List<TimeEntryModel> _parseList(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const ServerException('Некорректный список записей времени');
    }
    return decoded
        .whereType<Map>()
        .map((e) => TimeEntryModel.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty && !e.isVoided)
        .toList();
  }

  TimeEntryModel _parseOne(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      throw const ServerException('Некорректный ответ записи времени');
    }
    return TimeEntryModel.fromJson(Map<String, dynamic>.from(decoded));
  }

  static String? _str(Map<String, dynamic> json, List<String> keys) {
    for (final k in keys) {
      final v = json[k];
      if (v == null) continue;
      final s = v.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return null;
  }
}
