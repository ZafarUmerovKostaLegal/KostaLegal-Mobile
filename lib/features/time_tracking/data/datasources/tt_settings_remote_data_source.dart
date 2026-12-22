import 'dart:convert';

import '../../../../core/network/api_client.dart';
import '../../domain/entities/tt_catalog.dart';

abstract class TtSettingsRemoteDataSource {
  Future<List<TtClient>> listClients({bool includeArchived = false});
  Future<List<TtProject>> listProjects(String clientId);
  Future<List<TtTask>> listTasks(String clientId, String projectId);
  Future<TtTask> createTask(
    String clientId,
    String projectId,
    CreateTtTaskInput input,
  );
  Future<TtTask> patchTask(
    String clientId,
    String projectId,
    String taskId,
    PatchTtTaskInput input,
  );
  Future<void> deleteTask(String clientId, String projectId, String taskId);

  Future<List<TtExpenseCategory>> listExpenseCategories(
    String clientId, {
    bool includeArchived = false,
  });
  Future<TtExpenseCategory> createExpenseCategory(
    String clientId,
    CreateTtExpenseCategoryInput input,
  );
  Future<TtExpenseCategory> patchExpenseCategory(
    String clientId,
    String categoryId,
    PatchTtExpenseCategoryInput input,
  );
  Future<void> deleteExpenseCategory(String clientId, String categoryId);

  Future<List<TtTeam>> listTeams({bool includeArchived = false});
  Future<TtTeam> createTeam(CreateTtTeamInput input);
  Future<TtTeam> patchTeam(String teamId, PatchTtTeamInput input);
  Future<void> deleteTeam(String teamId);

  Future<List<TtOrgUser>> listOrgUsers();
}

class TtSettingsRemoteDataSourceImpl implements TtSettingsRemoteDataSource {
  TtSettingsRemoteDataSourceImpl({required ApiClient apiClient})
    : _api = apiClient;

  final ApiClient _api;
  static const _base = '/api/v1/time-tracking';

  @override
  Future<List<TtClient>> listClients({bool includeArchived = false}) async {
    final qs = includeArchived ? '?includeArchived=true' : '';
    final res = await _api.get('$_base/clients$qs');
    return _items(
        res.body,
      ).map(_parseClient).where((c) => c.id.isNotEmpty).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<List<TtProject>> listProjects(String clientId) async {
    final res = await _api.get('$_base/clients/$clientId/projects');
    return _items(
        res.body,
      ).map(_parseProject).where((p) => p.id.isNotEmpty).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  Future<List<TtTask>> listTasks(String clientId, String projectId) async {
    final res = await _api.get(
      '$_base/clients/$clientId/projects/$projectId/tasks',
    );
    final raw = jsonDecode(res.body);
    final list = raw is List ? raw : _items(res.body);
    return list
        .whereType<Map>()
        .map((e) => _parseTask(Map<String, dynamic>.from(e)))
        .where((t) => t.id.isNotEmpty)
        .toList();
  }

  @override
  Future<TtTask> createTask(
    String clientId,
    String projectId,
    CreateTtTaskInput input,
  ) async {
    final res = await _api.post(
      '$_base/clients/$clientId/projects/$projectId/tasks',
      body: {
        'name': input.name,
        'defaultBillableRate': input.defaultBillableRate,
        'billableByDefault': input.billableByDefault,
        'billingMode': input.billingMode,
        'flatFeeAmount': input.flatFeeAmount,
        'flatFeeCurrency': input.flatFeeCurrency,
      },
    );
    return _parseTask(Map<String, dynamic>.from(jsonDecode(res.body) as Map));
  }

  @override
  Future<TtTask> patchTask(
    String clientId,
    String projectId,
    String taskId,
    PatchTtTaskInput input,
  ) async {
    final body = <String, dynamic>{};
    if (input.name != null) body['name'] = input.name;
    if (input.defaultBillableRate != null) {
      body['defaultBillableRate'] = input.defaultBillableRate;
    }
    if (input.billableByDefault != null) {
      body['billableByDefault'] = input.billableByDefault;
    }
    if (input.billingMode != null) body['billingMode'] = input.billingMode;
    if (input.flatFeeAmount != null)
      body['flatFeeAmount'] = input.flatFeeAmount;
    if (input.flatFeeCurrency != null) {
      body['flatFeeCurrency'] = input.flatFeeCurrency;
    }
    final res = await _api.patch(
      '$_base/clients/$clientId/projects/$projectId/tasks/$taskId',
      body: body,
    );
    return _parseTask(Map<String, dynamic>.from(jsonDecode(res.body) as Map));
  }

  @override
  Future<void> deleteTask(
    String clientId,
    String projectId,
    String taskId,
  ) async {
    await _api.delete(
      '$_base/clients/$clientId/projects/$projectId/tasks/$taskId',
    );
  }

  @override
  Future<List<TtExpenseCategory>> listExpenseCategories(
    String clientId, {
    bool includeArchived = false,
  }) async {
    final qs = includeArchived ? '?includeArchived=true' : '';
    final res = await _api.get(
      '$_base/clients/$clientId/expense-categories$qs',
    );
    final raw = jsonDecode(res.body);
    final list = raw is List ? raw : _items(res.body);
    return list
        .whereType<Map>()
        .map((e) => _parseCategory(Map<String, dynamic>.from(e)))
        .where((c) => c.id.isNotEmpty)
        .toList();
  }

  @override
  Future<TtExpenseCategory> createExpenseCategory(
    String clientId,
    CreateTtExpenseCategoryInput input,
  ) async {
    final res = await _api.post(
      '$_base/clients/$clientId/expense-categories',
      body: {
        'name': input.name,
        'hasUnitPrice': input.hasUnitPrice,
        'sortOrder': input.sortOrder,
      },
    );
    return _parseCategory(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<TtExpenseCategory> patchExpenseCategory(
    String clientId,
    String categoryId,
    PatchTtExpenseCategoryInput input,
  ) async {
    final body = <String, dynamic>{};
    if (input.name != null) body['name'] = input.name;
    if (input.hasUnitPrice != null) body['hasUnitPrice'] = input.hasUnitPrice;
    if (input.isArchived != null) body['isArchived'] = input.isArchived;
    if (input.sortOrder != null) body['sortOrder'] = input.sortOrder;
    final res = await _api.patch(
      '$_base/clients/$clientId/expense-categories/$categoryId',
      body: body,
    );
    return _parseCategory(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<void> deleteExpenseCategory(String clientId, String categoryId) async {
    await _api.delete(
      '$_base/clients/$clientId/expense-categories/$categoryId',
    );
  }

  @override
  Future<List<TtTeam>> listTeams({bool includeArchived = false}) async {
    final qs = includeArchived ? '?include_archived=true' : '';
    final res = await _api.get('$_base/teams$qs');
    return _items(res.body).map(_parseTeam).whereType<TtTeam>().toList();
  }

  @override
  Future<TtTeam> createTeam(CreateTtTeamInput input) async {
    final res = await _api.post(
      '$_base/teams',
      body: {
        'name': input.name.trim(),
        'partnerAuthUserId': input.partnerAuthUserId,
        'memberAuthUserIds': input.memberAuthUserIds,
      },
    );
    final team = _parseTeam(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
    if (team == null) throw StateError('Invalid team response');
    return team;
  }

  @override
  Future<TtTeam> patchTeam(String teamId, PatchTtTeamInput input) async {
    final body = <String, dynamic>{};
    if (input.name != null) body['name'] = input.name!.trim();
    if (input.partnerAuthUserId != null) {
      body['partnerAuthUserId'] = input.partnerAuthUserId;
    }
    if (input.memberAuthUserIds != null) {
      body['memberAuthUserIds'] = input.memberAuthUserIds;
    }
    if (input.isArchived != null) body['isArchived'] = input.isArchived;
    final res = await _api.patch('$_base/teams/$teamId', body: body);
    final team = _parseTeam(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
    if (team == null) throw StateError('Invalid team response');
    return team;
  }

  @override
  Future<void> deleteTeam(String teamId) async {
    await _api.delete('$_base/teams/$teamId');
  }

  @override
  Future<List<TtOrgUser>> listOrgUsers() async {
    final res = await _api.get('$_base/users');
    return _items(res.body).map(_parseUser).whereType<TtOrgUser>().toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  }

  List<Map<String, dynamic>> _items(String body) {
    final raw = jsonDecode(body);
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (raw is Map) {
      final o = Map<String, dynamic>.from(raw);
      final list = o['items'] ?? o['data'] ?? o['results'];
      if (list is List) {
        return list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }

  TtClient _parseClient(Map<String, dynamic> o) {
    return TtClient(
      id: '${o['id'] ?? ''}',
      name: '${o['name'] ?? ''}'.trim().isEmpty
          ? 'Клиент'
          : '${o['name']}'.trim(),
    );
  }

  TtProject _parseProject(Map<String, dynamic> o) {
    final code = o['code'];
    return TtProject(
      id: '${o['id'] ?? ''}',
      name: '${o['name'] ?? ''}'.trim().isEmpty
          ? 'Проект'
          : '${o['name']}'.trim(),
      code: code == null || '$code'.trim().isEmpty ? null : '$code'.trim(),
    );
  }

  TtTask _parseTask(Map<String, dynamic> o) {
    final modeRaw = '${o['billing_mode'] ?? o['billingMode'] ?? 'hourly'}'
        .toLowerCase();
    final flat =
        modeRaw == 'flat_fee' ||
        modeRaw == 'flat' ||
        modeRaw == 'fixed' ||
        modeRaw == 'fixed_fee';
    return TtTask(
      id: '${o['id'] ?? ''}',
      projectId: '${o['project_id'] ?? o['projectId'] ?? ''}',
      name: '${o['name'] ?? ''}',
      defaultBillableRate: _num(
        o['default_billable_rate'] ?? o['defaultBillableRate'],
      ),
      billableByDefault:
          o['billable_by_default'] == true || o['billableByDefault'] == true,
      billingMode: flat ? 'flat_fee' : 'hourly',
      flatFeeAmount: _num(o['flat_fee_amount'] ?? o['flatFeeAmount']),
      flatFeeCurrency: _str(o['flat_fee_currency'] ?? o['flatFeeCurrency']),
    );
  }

  TtExpenseCategory _parseCategory(Map<String, dynamic> o) {
    final usage = _num(o['usage_count'] ?? o['usageCount'])?.toInt() ?? 0;
    final deletable = o['deletable'] == true || usage == 0;
    return TtExpenseCategory(
      id: '${o['id'] ?? ''}',
      clientId: '${o['client_id'] ?? o['clientId'] ?? ''}',
      name: '${o['name'] ?? ''}',
      hasUnitPrice: o['has_unit_price'] == true || o['hasUnitPrice'] == true,
      isArchived: o['is_archived'] == true || o['isArchived'] == true,
      sortOrder: _num(o['sort_order'] ?? o['sortOrder'])?.toInt(),
      usageCount: usage,
      deletable: deletable,
    );
  }

  TtTeam? _parseTeam(Map<String, dynamic> o) {
    final id = '${o['id'] ?? ''}'.trim();
    if (id.isEmpty) return null;
    final partner =
        _num(o['partner_auth_user_id'] ?? o['partnerAuthUserId'])?.toInt() ?? 0;
    final memberRaw =
        o['member_auth_user_ids'] ?? o['memberAuthUserIds'] ?? o['members'];
    final members = <int>[];
    if (memberRaw is List) {
      for (final item in memberRaw) {
        if (item is num) {
          members.add(item.toInt());
        } else if (item is Map) {
          final id = _num(item['auth_user_id'] ?? item['authUserId'])?.toInt();
          if (id != null) members.add(id);
        } else {
          final n = int.tryParse('$item');
          if (n != null) members.add(n);
        }
      }
    }
    return TtTeam(
      id: id,
      name: '${o['name'] ?? ''}'.trim(),
      partnerAuthUserId: partner,
      memberAuthUserIds: members,
      isArchived: o['is_archived'] == true || o['isArchived'] == true,
      partnerDisplayName: _str(
        o['partner_display_name'] ?? o['partnerDisplayName'],
      ),
    );
  }

  TtOrgUser? _parseUser(Map<String, dynamic> o) {
    final id = _num(o['auth_user_id'] ?? o['authUserId'] ?? o['id'])?.toInt();
    if (id == null || id <= 0) return null;
    return TtOrgUser(
      authUserId: id,
      email: _str(o['email']) ?? '',
      displayName: _str(o['display_name'] ?? o['displayName']),
      role: _str(o['role']),
    );
  }

  num? _num(dynamic v) {
    if (v == null || v == '') return null;
    if (v is num) return v;
    return num.tryParse('$v');
  }

  String? _str(dynamic v) {
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty ? null : s;
  }
}
