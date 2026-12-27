import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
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

  Future<Expense> create(CreateExpenseParams params);

  Future<Expense> update(String id, UpdateExpenseParams params);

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
    String kind = 'payment_document',
  });

  Future<List<ExpenseCategoryOption>> projectCategories(String projectId);

  Future<CbuRates> cbuRates(String date);
}

class ExpensesRemoteDataSourceImpl implements ExpensesRemoteDataSource {
  ExpensesRemoteDataSourceImpl({required ApiClient apiClient})
    : _api = apiClient;

  static const _base = '/api/v1/expenses';

  final ApiClient _api;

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
    put('sortBy', query.sortBy);
    put('sortOrder', query.sortOrder);
    return qs;
  }

  @override
  Future<Expense> getById(String id) async {
    final res = await _api.get('$_base/${Uri.encodeComponent(id)}');
    return decodeExpense(res.body);
  }

  static String _ymd(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  Future<Expense> create(CreateExpenseParams params) async {
    final card = (params.reimbursementCardNumber ?? '').replaceAll(
      RegExp(r'\D'),
      '',
    );
    String? text(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    final body = <String, dynamic>{
      'description': params.description.trim(),
      'expenseDate': _ymd(params.date),
      'amountUzs': params.amount,
      'exchangeRate': params.exchangeRate,
      'expenseType': params.expenseType,
      'isReimbursable': params.isReimbursable,
      'paymentMethod': params.paymentMethod,
      if (params.paymentMethod == 'cash' && card.isNotEmpty)
        'reimbursementCardNumber': card,
      if (text(params.projectId) case final v?) 'projectId': v,
      if (text(params.expenseCategoryId) case final v?) 'expenseCategoryId': v,
      if (text(params.vendor) case final v?) 'vendor': v,
      if (text(params.comment) case final v?) 'comment': v,
    };
    final res = await _api.post(_base, body: body);
    return decodeExpense(res.body);
  }

  @override
  Future<Expense> update(String id, UpdateExpenseParams params) async {
    final res = await _api.put(
      '$_base/${Uri.encodeComponent(id)}',
      body: {
        'description': params.description.trim(),
        'amountUzs': params.amount,
        if (params.date case final date?) 'expenseDate': _ymd(date),
        'comment': params.comment.trim(),
      },
    );
    return decodeExpense(res.body);
  }

  @override
  Future<void> delete(String id) =>
      _api.delete('$_base/${Uri.encodeComponent(id)}');

  @override
  Future<Expense> submitAction({
    required String id,
    required ExpenseAction action,
    String? reason,
  }) async {
    final path = '$_base/${Uri.encodeComponent(id)}/${action.path}';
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
    String kind = 'payment_document',
  }) async {
    final res = await _api.multipart(
      'POST',
      '$_base/${Uri.encodeComponent(id)}/attachments',
      fields: {'attachmentKind': kind},
      fileField: 'file',
      filePath: filePath,
      fileName: fileName,
      timeout: const Duration(minutes: 2),
    );
    return decodeExpense(res.body);
  }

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
