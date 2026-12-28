import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense_sections.dart';
import 'package:kosta_legal/features/expenses/domain/expense_form.dart';
import 'package:kosta_legal/features/expenses/domain/repositories/expenses_repository.dart';

const draft = Expense(
  id: 'existing',
  amount: 14000,
  currency: 'UZS',
  status: ExpenseStatus.draft,
  description: 'Travel',
);

final taxi = ExpenseInput(
  amount: 25,
  description: ' taxi ',
  date: DateTime(2026, 1, 2),
  expenseType: 'other',
  isReimbursable: false,
  paymentMethod: 'transfer',
  exchangeRate: 12000,
);

class FakeExpensesRepository implements ExpensesRepository {
  Future<Either<Failure, List<Expense>>> Function(ExpensesListQuery)? onList;
  Future<Either<Failure, Expense>> Function(String)? onDetail;
  Future<Either<Failure, Expense>> Function(ExpenseInput)? onCreate;
  Future<Either<Failure, Expense>> Function(String, ExpenseAction, String?)?
  onAction;

  final queries = <ExpensesListQuery>[];
  final creates = <ExpenseInput>[];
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
  Future<Either<Failure, ExpensesListResult>> Function(ExpensesListQuery)?
  onPage;

  @override
  Future<Either<Failure, ExpensesListResult>> listPage(
    ExpensesListQuery query,
  ) async {
    if (query.limit == 1) {
      countQueries.add(query);
      return const Right(ExpensesListResult(items: [], total: 4));
    }
    if (onPage case final page?) {
      queries.add(query);
      return page(query);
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
  Future<Either<Failure, Expense>> create(ExpenseInput input) async {
    creates.add(input);
    final create = onCreate;
    return create == null ? const Right(draft) : await create(input);
  }

  final updates = <(String, ExpenseInput)>[];
  final deletes = <String>[];
  Failure? writeFailure;

  @override
  Future<Either<Failure, Expense>> update(String id, ExpenseInput input) async {
    updates.add((id, input));
    final failure = writeFailure;
    if (failure != null) return Left(failure);
    return Right(draft.copyWith(description: input.description));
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

  final uploads = <(String, String, ExpenseFileKind)>[];
  Failure? uploadFailure;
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
    ExpenseFileKind kind = ExpenseFileKind.document,
  }) async {
    uploads.add((id, fileName, kind));
    final failure = uploadFailure;
    return failure == null ? getById(id) : Left(failure);
  }

  final removedFiles = <(String, String)>[];
  Either<Failure, Uint8List> file = Right(Uint8List.fromList('%PDF'.codeUnits));
  List<ExpensePerson> people = const [];
  List<ExpenseProjectOption> projectList = const [];
  ApprovalRouting routing = const ApprovalRouting();
  final rateDates = <String>[];
  Failure? ratesFailure;

  @override
  Future<Either<Failure, Expense>> deleteAttachment(
    String id,
    String attachmentId,
  ) async {
    removedFiles.add((id, attachmentId));
    return getById(id);
  }

  @override
  Future<Either<Failure, Uint8List>> attachmentFile(
    String id,
    String attachmentId,
  ) async => file;

  @override
  Future<Either<Failure, List<ExpensePerson>>> partners() async =>
      Right(people);

  List<ExpensePerson> staff = const [];

  @override
  Future<Either<Failure, List<ExpensePerson>>> authors() async => Right(staff);

  @override
  Future<Either<Failure, List<ExpenseProjectOption>>> projects() async =>
      Right(projectList);

  @override
  Future<Either<Failure, ApprovalRouting>> approvalRouting() async =>
      Right(routing);

  @override
  Future<Either<Failure, List<ExpenseCategoryOption>>> projectCategories(
    String projectId,
  ) async => Right(categories);

  @override
  Future<Either<Failure, CbuRates>> cbuRates(String date) async {
    rateDates.add(date);
    final failure = ratesFailure;
    return failure == null ? Right(rates) : Left(failure);
  }
}
