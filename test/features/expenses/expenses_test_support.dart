import 'package:dartz/dartz.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense_sections.dart';
import 'package:kosta_legal/features/expenses/domain/repositories/expenses_repository.dart';

const draft = Expense(
  id: 'existing',
  amount: 14000,
  currency: 'UZS',
  status: ExpenseStatus.draft,
  description: 'Travel',
);

class FakeExpensesRepository implements ExpensesRepository {
  Future<Either<Failure, List<Expense>>> Function(ExpensesListQuery)? onList;
  Future<Either<Failure, Expense>> Function(String)? onDetail;
  Future<Either<Failure, Expense>> Function(CreateExpenseParams)? onCreate;
  Future<Either<Failure, Expense>> Function(String, ExpenseAction, String?)?
  onAction;

  final queries = <ExpensesListQuery>[];
  final creates = <CreateExpenseParams>[];
  final actions = <(String, ExpenseAction, String?)>[];

  @override
  Future<Either<Failure, List<Expense>>> list({
    ExpensesListQuery query = const ExpensesListQuery(),
  }) async {
    queries.add(query);
    final list = onList;
    return list == null ? const Right([draft]) : await list(query);
  }

  Future<Either<Failure, CashLedger>> Function(String?)? onCash;

  final countQueries = <ExpensesListQuery>[];

  @override
  Future<Either<Failure, ExpensesListResult>> listPage(
    ExpensesListQuery query,
  ) async {
    if (query.limit == 1 && query.status == 'pending_approval') {
      countQueries.add(query);
      return const Right(ExpensesListResult(items: [], total: 4));
    }
    final result = await list(query: query);
    return result.map((items) => ExpensesListResult(items: items));
  }

  @override
  Future<Either<Failure, CashLedger>> cash({String? search}) async {
    final cash = onCash;
    return cash == null
        ? const Right(CashLedger(balance: 0, balanceSet: false, history: []))
        : await cash(search);
  }

  @override
  Future<Either<Failure, Expense>> getById(String id) async {
    final detail = onDetail;
    return detail == null ? const Right(draft) : await detail(id);
  }

  @override
  Future<Either<Failure, Expense>> create(CreateExpenseParams params) async {
    creates.add(params);
    final create = onCreate;
    return create == null ? const Right(draft) : await create(params);
  }

  final updates = <(String, UpdateExpenseParams)>[];
  final deletes = <String>[];
  Failure? writeFailure;

  @override
  Future<Either<Failure, Expense>> update(
    String id,
    UpdateExpenseParams params,
  ) async {
    updates.add((id, params));
    final failure = writeFailure;
    if (failure != null) return Left(failure);
    return Right(draft.copyWith(description: params.description));
  }

  @override
  Future<Either<Failure, void>> delete(String id) async {
    deletes.add(id);
    final failure = writeFailure;
    return failure == null ? const Right(null) : Left(failure);
  }

  @override
  Future<Either<Failure, Expense>> submitAction({
    required String id,
    required ExpenseAction action,
    String? reason,
  }) async {
    actions.add((id, action, reason));
    final submit = onAction;
    return submit == null
        ? const Right(draft)
        : await submit(id, action, reason);
  }

  final uploads = <(String, String)>[];
  List<ExpenseCategoryOption> categories = const [];
  CbuRates rates = const CbuRates(
    uzsPerUsd: 12000,
    uzsPerUnit: {'USD': 12000, 'EUR': 13000},
  );

  @override
  Future<Either<Failure, Expense>> uploadAttachment({
    required String id,
    required String filePath,
    required String fileName,
    String kind = 'payment_document',
  }) async {
    uploads.add((id, fileName));
    return getById(id);
  }

  @override
  Future<Either<Failure, List<ExpenseCategoryOption>>> projectCategories(
    String projectId,
  ) async => Right(categories);

  @override
  Future<Either<Failure, CbuRates>> cbuRates(String date) async => Right(rates);
}
