import 'dart:convert';

import '../../../../core/auth/hidden_accounts.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/entities/tt_review_event.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import 'tt_confirmations_parser.dart';
import 'tt_reports_parser.dart';

class TtAdminGateway implements TtReportsRepository, TtOverviewRepository {
  const TtAdminGateway(this._api);

  final ApiClient _api;
  static const _base = '/api/v1/time-tracking';
  static const _confirmations = '$_base/reports/partner-confirmations';

  @override
  Future<List<TtPendingReport>> listPending() async {
    final response = await _api.get('$_confirmations/pending');
    return _rows(response.body, const ['items'])
        .map(
          (row) => TtPendingReport(
            id: '${row['id'] ?? ''}',
            title:
                '${row['title'] ?? row['projectName'] ?? row['project_name'] ?? 'Отчёт'}',
            status: '${row['status'] ?? ''}',
            dateFrom: '${row['dateFrom'] ?? row['date_from'] ?? ''}',
            dateTo: '${row['dateTo'] ?? row['date_to'] ?? ''}',
          ),
        )
        .where((report) => report.id.isNotEmpty)
        .toList();
  }

  static String _confirmation(String id) =>
      '$_confirmations/${Uri.encodeComponent(id)}';

  static String _scopes(String projectId) =>
      '$_base/projects/${Uri.encodeComponent(projectId)}/scope-definitions';

  @override
  Future<TtPartnerConfirmation> confirm(String id) async {
    final response = await _api.post('${_confirmation(id)}/confirm');
    return parseTtPartnerConfirmation(response.body);
  }

  @override
  Future<TtPartnerConfirmation> submitPreview({
    required String projectId,
    required String dateFrom,
    required String dateTo,
  }) async {
    final response = await _api.post(
      '$_confirmations/submit-from-preview',
      body: {'projectId': projectId, 'dateFrom': dateFrom, 'dateTo': dateTo},
    );
    return parseTtPartnerConfirmation(response.body);
  }

  @override
  Future<TtReportPage> fetchReport(TtReportQuery query) async {
    final response = await _api.get(
      query.endpointPath,
      queryParameters: query.toQueryParameters(),
      timeout: const Duration(seconds: 60),
    );
    return parseTtReportPage(response.body, query);
  }

  @override
  Future<TtReportFile> exportReport(
    TtReportQuery query,
    TtExportFormat format,
  ) async {
    final path = Uri(
      path: '${query.endpointPath}/export',
      queryParameters: query.toExportParameters(format),
    );
    final response = await _api.getBinary('$path');
    final type = response.headers['content-type'] ?? '';
    if (type.contains('json') || type.contains('html')) {
      throw const ServerException('Сервер вернул ответ без файла');
    }
    return TtReportFile(
      name:
          'Отчёт ${query.type.label.toLowerCase()} '
          '${query.dateFrom}_${query.dateTo}.${format.apiValue}',
      bytes: response.bodyBytes,
    );
  }

  @override
  Future<List<TtReportFilterUser>> listFilterUsers() async {
    final response = await _api.get('$_base/reports/users-for-filter');
    return [
      for (final user in parseTtReportFilterUsers(response.body))
        if (!isHiddenSystemUser(email: user.email, name: user.displayName))
          user,
    ];
  }

  @override
  Future<TtPendingPage> listPendingConfirmations({
    bool allScope = false,
    TtReviewPriority? priority,
    int page = 1,
    int pageSize = 50,
  }) async {
    final response = await _api.get(
      '$_confirmations/pending',
      queryParameters: {
        if (allScope) 'scope': 'all',
        'priority': ?priority?.apiValue,
        'page': '$page',
        'pageSize': '$pageSize',
      },
    );
    return parseTtPendingPage(response.body);
  }

  @override
  Future<List<TtPartnerConfirmation>> listConfirmedConfirmations({
    String? dateFrom,
    String? dateTo,
    String? before,
  }) async {
    final params = {
      'dateFrom': ?dateFrom,
      'dateTo': ?dateTo,
      'before': ?before,
    };
    final response = await _api.get(
      '$_confirmations/confirmed',
      queryParameters: params.isEmpty ? null : params,
      timeout: const Duration(seconds: 30),
    );
    return parseTtPartnerConfirmations(response.body);
  }

  @override
  Future<void> deleteConfirmation(String id) async {
    await _api.delete(_confirmation(id));
  }

  @override
  Future<void> setPriority(String id, TtReviewPriority priority) async {
    await _api.patch(
      _confirmation(id),
      body: {'reviewPriority': priority.apiValue},
    );
  }

  @override
  Future<void> revokeSignature(String id, int partnerId) async {
    await _api.delete('${_confirmation(id)}/signatures/$partnerId');
  }

  @override
  Future<List<TtReviewEvent>> listHistory(String id) async {
    final response = await _api.get(
      '${_confirmation(id)}/history',
      allowErrorStatuses: const {404, 405},
    );
    if (response.statusCode >= 400) {
      throw const ServerException('Сервер пока не отдаёт историю этого отчёта');
    }
    return parseTtReviewEvents(response.body);
  }

  @override
  Future<List<TtReportComment>> listComments(String id) async {
    final response = await _api.get('${_confirmation(id)}/comments');
    return parseTtReportComments(response.body);
  }

  @override
  Future<TtReportComment> addComment(String id, String text) async {
    final response = await _api.post(
      '${_confirmation(id)}/comments',
      body: {'text': text},
    );
    return parseTtReportComment(response.body);
  }

  @override
  Future<TtReportComment> editComment(
    String id,
    String commentId,
    String text,
  ) async {
    final response = await _api.patch(
      '${_confirmation(id)}/comments/${Uri.encodeComponent(commentId)}',
      body: {'text': text},
    );
    return parseTtReportComment(response.body);
  }

  @override
  Future<Map<String, String>> listScopeNames(String projectId) async {
    final response = await _api.get(_scopes(projectId));
    return parseTtScopeNames(response.body);
  }

  @override
  Future<void> saveScopeName(
    String projectId,
    String color,
    String name,
  ) async {
    await _api.put(
      _scopes(projectId),
      body: {'color': color, 'description': name},
    );
  }

  @override
  Future<void> setEntryColor({
    required int authUserId,
    required String entryId,
    String? color,
  }) async {
    await _api.patch(
      '$_base/users/$authUserId/time-entries/${Uri.encodeComponent(entryId)}',
      body: {'scopeColor': color},
    );
  }

  @override
  Future<void> releaseEntry({
    required int authUserId,
    required String entryId,
  }) async {
    await _api.delete(
      '$_base/users/$authUserId/time-entries/${Uri.encodeComponent(entryId)}',
      body: {'voidKind': 'reallocated'},
    );
  }

  @override
  Future<List<TtUser>> listUsers() async {
    final response = await _api.get('$_base/users');
    return _rows(response.body, const ['items'])
        .where((row) => row['isArchived'] != true && row['is_archived'] != true)
        .map(
          (row) => TtUser(
            id:
                (_number(row['id']) ??
                        _number(row['authUserId']) ??
                        _number(row['auth_user_id']))
                    ?.toInt() ??
                0,
            name: '${row['displayName'] ?? row['display_name'] ?? ''}',
            email: '${row['email'] ?? ''}',
            capacity:
                (_number(row['weeklyCapacityHours']) ??
                        _number(row['weekly_capacity_hours']))
                    ?.toDouble(),
            blocked: row['isBlocked'] == true || row['is_blocked'] == true,
          ),
        )
        .where(
          (user) =>
              user.id > 0 &&
              !isHiddenSystemUser(email: user.email, name: user.name),
        )
        .toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
  }

  static Iterable<Map<String, Object?>> _rows(
    String body,
    List<String> envelopeKeys,
  ) {
    final decoded = jsonDecode(body);
    if (decoded is List) return decoded.whereType<Map<String, Object?>>();
    if (decoded is Map<String, Object?>) {
      for (final key in envelopeKeys) {
        final value = decoded[key];
        if (value is List) return value.whereType<Map<String, Object?>>();
      }
    }
    return const [];
  }

  static num? _number(Object? value) => value is num ? value : null;
}
