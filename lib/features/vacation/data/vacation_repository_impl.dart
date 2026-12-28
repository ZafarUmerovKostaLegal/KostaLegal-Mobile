import 'dart:convert';
import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../domain/entities/vacation_models.dart';
import '../domain/repositories/vacation_repository.dart';
import 'vacation_parsers.dart';

const _base = '/api/v1/vacations';

class VacationRepositoryImpl implements VacationRepository {
  VacationRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Object? _json(String body) => body.trim().isEmpty ? null : jsonDecode(body);

  Map<String, dynamic> _map(String body) {
    final v = _json(body);
    return v is Map<String, dynamic> ? v : const {};
  }

  LeaveRequest _request(String body) {
    final parsed = parseLeaveRequest(_json(body));
    if (parsed == null) throw const FormatException('Неверный ответ заявки');
    return parsed;
  }

  @override
  Future<List<LeaveKind>> fetchKinds() async {
    final res = await _api.get('$_base/leave-kinds');
    return parseLeaveKinds(_json(res.body));
  }

  @override
  Future<LeaveBalance> fetchBalance(int year, {int? employeeUserId}) async {
    final res = await _api.get(
      '$_base/leave-balance',
      queryParameters: {
        'year': '$year',
        if (employeeUserId != null) 'employeeUserId': '$employeeUserId',
      },
    );
    return parseLeaveBalance(_map(res.body));
  }

  @override
  Future<List<VacationPartner>> fetchPartners() async {
    final res = await _api.get('$_base/partners');
    return parsePartners(_json(res.body));
  }

  @override
  Future<List<LeaveRequest>> fetchRequests(LeaveScope scope) async {
    final res = await _api.get(
      '$_base/leave-requests',
      queryParameters: {
        'scope': switch (scope) {
          LeaveScope.mine => 'mine',
          LeaveScope.toDecide => 'to_decide',
          LeaveScope.all => 'all',
        },
        'status': 'any',
      },
    );
    return parseLeaveRequests(_json(res.body));
  }

  @override
  Future<LeaveBadge> fetchBadge() async {
    final res = await _api.get('$_base/leave-requests/pending/badge');
    return parseLeaveBadge(_map(res.body));
  }

  @override
  Future<List<AbsenceDay>> fetchAbsenceDays(int year) async {
    final res = await _api.get(
      '$_base/schedule/absence-days',
      queryParameters: {'year': '$year'},
      timeout: const Duration(seconds: 30),
    );
    return parseAbsenceDays(_json(res.body));
  }

  @override
  Future<LeaveRequest> create(LeaveRequestDraft draft) async {
    final reason = draft.reason?.trim();
    final res = await _api.post(
      '$_base/leave-requests',
      body: {
        'kind': draft.kind,
        'date_from': draft.dateFrom,
        'date_to': draft.dateTo,
        'partner_user_id': draft.partnerUserId,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
        'employee_user_id': ?draft.employeeUserId,
        'employee_full_name': ?draft.employeeName,
      },
    );
    return _request(res.body);
  }

  Future<LeaveRequest> _act(
    int id,
    String action,
    String key,
    String? text,
  ) async {
    final t = text?.trim();
    final res = await _api.post(
      '$_base/leave-requests/$id/$action',
      body: {if (t != null && t.isNotEmpty) key: t},
    );
    return _request(res.body);
  }

  @override
  Future<LeaveRequest> approve(int id, {String? reason}) =>
      _act(id, 'approve', 'decision_reason', reason);

  @override
  Future<LeaveRequest> decline(int id, {String? reason}) =>
      _act(id, 'decline', 'decision_reason', reason);

  @override
  Future<LeaveRequest> withdraw(int id, {String? reason}) =>
      _act(id, 'withdraw', 'reason', reason);

  @override
  Future<LeaveRequest> cancel(int id, {String? reason}) =>
      _act(id, 'cancel', 'reason', reason);

  @override
  Future<void> delete(int id) => _api.delete('$_base/leave-requests/$id');

  @override
  Future<Uint8List> application(int id) async =>
      (await _api.getBinary('$_base/leave-requests/$id/pdf')).bodyBytes;
}
