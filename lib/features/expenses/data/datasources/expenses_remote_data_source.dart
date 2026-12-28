import 'dart:typed_data';

import '../../../../core/error/exceptions.dart';
import '../../../../core/auth/hidden_accounts.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../../domain/expense_report.dart';
import '../../domain/expenses_workflow.dart';
import '../models/expense_json.dart';

export '../models/expense_json.dart' show parseExpense;

abstract class ExpensesRemoteDataSource {
  Future<List<Expense>> list({
    ExpensesListQuery query = const ExpensesListQuery(),
  });

  Future<ExpensesListResult> listPage(ExpensesListQuery query);

  Future<CashLedger> cash({String? search});

  Future<Expense> getById(String id);

  Future<Expense> create(ExpenseInput input);

  Future<Expense> update(String id, ExpenseInput input);

  Future<void> delete(String id);

  Future<Expense> submitAction({
    required String id,
    required ExpenseAction action,
    String? reason,
  });

  Future<Expense> uploadAttachment({
    required String id,
    required String filePath,
    required String fileName,
    ExpenseFileKind kind = ExpenseFileKind.document,
  });

  Future<Expense> deleteAttachment(String id, String attachmentId);

  Future<Uint8List> attachmentFile(String id, String attachmentId);

  Future<List<ExpensePerson>> partners();

  Future<List<ExpensePerson>> authors();

  Future<List<ExpenseProjectOption>> projects();

  Future<ApprovalRouting> approvalRouting();

  Future<List<ExpenseCategoryOption>> projectCategories(String projectId);

  Future<CbuRates> cbuRates(String date);
}

class ExpensesRemoteDataSourceImpl implements ExpensesRemoteDataSource {
  ExpensesRemoteDataSourceImpl({required ApiClient apiClient})
    : _api = apiClient;

  static const _base = '/api/v1/expenses';

  final ApiClient _api;

  String _path(String id) => '$_base/${Uri.encodeComponent(id)}';

  String _file(String id, String attachmentId) =>
      '${_path(id)}/attachments/${Uri.encodeComponent(attachmentId)}';

  @override
  Future<List<Expense>> list({
    ExpensesListQuery query = const ExpensesListQuery(),
  }) async {
    final res = await _api.get(_base, queryParameters: _params(query));
    return decodeExpenseList(res.body);
  }

  @override
  Future<ExpensesListResult> listPage(ExpensesListQuery query) async {
    final res = await _api.get(_base, queryParameters: _params(query));
    return decodeExpenseListResult(res.body);
  }

  @override
  Future<CashLedger> cash({String? search}) async {
    final q = search?.trim() ?? '';
    final res = await _api.get(
      '$_base/cash',
      queryParameters: q.isEmpty ? null : {'q': q},
    );
    return decodeCashLedger(res.body);
  }

  Map<String, String> _params(ExpensesListQuery query) {
    final qs = <String, String>{'limit': '${query.limit}'};
    if (query.skip != null) qs['skip'] = '${query.skip}';
    if (query.status != null && query.status!.isNotEmpty) {
      qs['status'] = query.status!;
    }
    if (query.dateFrom != null && query.dateFrom!.isNotEmpty) {
      qs['dateFrom'] = query.dateFrom!;
    }
    if (query.dateTo != null && query.dateTo!.isNotEmpty) {
      qs['dateTo'] = query.dateTo!;
    }
    if (query.q != null && query.q!.trim().isNotEmpty) {
      qs['q'] = query.q!.trim();
    }
    if (query.projectId != null && query.projectId!.trim().isNotEmpty) {
      qs['projectId'] = query.projectId!.trim();
    }
    void put(String key, Object? value) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) qs[key] = text;
    }

    put('scopeMode', query.scopeMode);
    put('expenseType', query.expenseType);
    put('excludeExpenseType', query.excludeExpenseType);
    put('expenseSubtype', query.expenseSubtype);
    put('paymentMethod', query.paymentMethod);
    put('isReimbursable', query.isReimbursable);
    put('employeeUserId', query.authorUserId);
    put('partnerUserId', query.partnerUserId);
    if (query.awaitingReimbursement) put('awaitingReimbursement', true);
    if (query.awaitingPayment) put('awaitingPayment', true);
    put('sortBy', query.sortBy);
    put('sortOrder', query.sortOrder);
    return qs;
  }

  @override
  Future<Expense> getById(String id) async {
    final res = await _api.get(_path(id));
    return decodeExpense(res.body);
  }

  static String? _text(String? value) {
    final text = (value ?? '').trim();
    return text.isEmpty ? null : text;
  }

  Map<String, dynamic> _required(ExpenseInput input) {
    final card = (input.reimbursementCardNumber ?? '').replaceAll(
      RegExp(r'\D'),
      '',
    );
    return {
      'description': input.description.trim(),
      'expenseDate': expenseIsoDate(input.date),
      'amountUzs': input.amount,
      'exchangeRate': input.exchangeRate,
      'expenseType': input.expenseType,
      'isReimbursable': input.isReimbursable,
      'paymentMethod': input.paymentMethod,
      if (input.paymentMethod == 'cash' && card.isNotEmpty)
        'reimbursementCardNumber': card,
      'expenseSubtype': ?_text(input.expenseSubtype),
      'businessPurpose': ?_text(input.businessPurpose),
    };
  }

  @override
  Future<Expense> create(ExpenseInput input) async {
    final res = await _api.post(
      _base,
      body: {
        ..._required(input),
        'partnerUserId': ?input.partnerUserId,
        'projectId': ?_text(input.projectId),
        'expenseCategoryId': ?_text(input.expenseCategoryId),
        'vendor': ?_text(input.vendor),
        'comment': ?_text(input.comment),
      },
    );
    return decodeExpense(res.body);
  }

  @override
  Future<Expense> update(String id, ExpenseInput input) async {
    final res = await _api.put(
      _path(id),
      body: {
        ..._required(input),
        'partnerUserId': input.partnerUserId,
        'projectId': _text(input.projectId) ?? '',
        'expenseCategoryId': _text(input.expenseCategoryId) ?? '',
        'vendor': _text(input.vendor) ?? '',
        'comment': _text(input.comment) ?? '',
      },
    );
    return decodeExpense(res.body);
  }

  @override
  Future<void> delete(String id) => _api.delete(_path(id));

  @override
  Future<Expense> submitAction({
    required String id,
    required ExpenseAction action,
    String? reason,
  }) async {
    final path = '${_path(id)}/${action.path}';
    final Map<String, dynamic>? body;
    if (action.needsReason) {
      final trimmed = (reason ?? '').trim();
      if (trimmed.isEmpty) {
        throw ServerException(ExpensesWorkflow.missingReason(action));
      }
      body = {action.reasonField: trimmed};
    } else {
      body = null;
    }
    final res = await _api.post(path, body: body);
    return decodeExpense(res.body);
  }

  @override
  Future<Expense> uploadAttachment({
    required String id,
    required String filePath,
    required String fileName,
    ExpenseFileKind kind = ExpenseFileKind.document,
  }) async {
    final res = await _api.multipart(
      'POST',
      '${_path(id)}/attachments',
      fields: {
        if (kind != ExpenseFileKind.legacy) 'attachmentKind': kind.apiValue,
      },
      fileField: 'file',
      filePath: filePath,
      fileName: fileName,
      timeout: const Duration(minutes: 2),
    );
    return decodeExpense(res.body);
  }

  @override
  Future<Expense> deleteAttachment(String id, String attachmentId) async {
    final res = await _api.post('${_file(id, attachmentId)}/delete');
    return decodeExpense(res.body);
  }

  @override
  Future<Uint8List> attachmentFile(String id, String attachmentId) async =>
      (await _api.getBinary(
        '${_file(id, attachmentId)}/file',
        timeout: const Duration(minutes: 2),
      )).bodyBytes;

  @override
  Future<List<ExpensePerson>> partners() async =>
      decodeExpensePeople((await _api.get('/api/v1/users/partners')).body);

  @override
  Future<List<ExpensePerson>> authors() async => decodeExpensePeople(
    (await _api.get('/api/v1/users/colleagues')).body,
    activeOnly: true,
  ).where((p) => !isHiddenSystemUser(email: p.email, name: p.name)).toList();

  @override
  Future<List<ExpenseProjectOption>> projects() async => decodeExpenseProjects(
    (await _api.get('/api/v1/time-tracking/projects-for-expenses')).body,
  );

  @override
  Future<ApprovalRouting> approvalRouting() async => decodeApprovalRouting(
    (await _api.get('/api/v1/approval-routing-meta')).body,
  );

  @override
  Future<List<ExpenseCategoryOption>> projectCategories(
    String projectId,
  ) async {
    final res = await _api.get(
      '/api/v1/time-tracking/projects/${Uri.encodeComponent(projectId)}/expense-categories',
    );
    return decodeExpenseCategories(res.body);
  }

  @override
  Future<CbuRates> cbuRates(String date) async {
    final res = await _api.get(
      '/api/v1/cbu-rates',
      queryParameters: {'date': date},
      timeout: const Duration(seconds: 20),
    );
    return decodeCbuRates(res.body);
  }
}
