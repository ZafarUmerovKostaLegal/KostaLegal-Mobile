import 'dart:typed_data';

import 'package:dartz/dartz.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../../domain/repositories/expenses_repository.dart';
import '../datasources/expenses_remote_data_source.dart';

class ExpensesRepositoryImpl implements ExpensesRepository {
  ExpensesRepositoryImpl({required ExpensesRemoteDataSource remote})
    : _remote = remote;

  final ExpensesRemoteDataSource _remote;

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Right(await run());
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure(userErrorText(e)));
    }
  }

  @override
  Future<Either<Failure, List<Expense>>> list({
    ExpensesListQuery query = const ExpensesListQuery(),
  }) {
    return _guard(() => _remote.list(query: query));
  }

  @override
  Future<Either<Failure, ExpensesListResult>> listPage(
    ExpensesListQuery query,
  ) {
    return _guard(() => _remote.listPage(query));
  }

  @override
  Future<Either<Failure, CashLedger>> cash({String? search}) {
    return _guard(() => _remote.cash(search: search));
  }

  @override
  Future<Either<Failure, Expense>> getById(String id) {
    return _guard(() => _remote.getById(id));
  }

  @override
  Future<Either<Failure, Expense>> create(ExpenseInput input) {
    return _guard(() => _remote.create(input));
  }

  @override
  Future<Either<Failure, Expense>> update(String id, ExpenseInput input) {
    return _guard(() => _remote.update(id, input));
  }

  @override
  Future<Either<Failure, void>> delete(String id) {
    return _guard(() => _remote.delete(id));
  }

  @override
  Future<Either<Failure, Expense>> submitAction({
    required String id,
    required ExpenseAction action,
    String? reason,
  }) {
    return _guard(
      () => _remote.submitAction(id: id, action: action, reason: reason),
    );
  }

  @override
  Future<Either<Failure, Expense>> uploadAttachment({
    required String id,
    required String filePath,
    required String fileName,
    ExpenseFileKind kind = ExpenseFileKind.document,
  }) {
    return _guard(
      () => _remote.uploadAttachment(
        id: id,
        filePath: filePath,
        fileName: fileName,
        kind: kind,
      ),
    );
  }

  @override
  Future<Either<Failure, Expense>> deleteAttachment(
    String id,
    String attachmentId,
  ) => _guard(() => _remote.deleteAttachment(id, attachmentId));

  @override
  Future<Either<Failure, Uint8List>> attachmentFile(
    String id,
    String attachmentId,
  ) => _guard(() => _remote.attachmentFile(id, attachmentId));

  @override
  Future<Either<Failure, List<ExpensePerson>>> partners() =>
      _guard(_remote.partners);

  @override
  Future<Either<Failure, List<ExpensePerson>>> authors() =>
      _guard(_remote.authors);

  @override
  Future<Either<Failure, List<ExpenseProjectOption>>> projects() =>
      _guard(_remote.projects);

  @override
  Future<Either<Failure, ApprovalRouting>> approvalRouting() =>
      _guard(_remote.approvalRouting);

  @override
  Future<Either<Failure, List<ExpenseCategoryOption>>> projectCategories(
    String projectId,
  ) {
    return _guard(() => _remote.projectCategories(projectId));
  }

  @override
  Future<Either<Failure, CbuRates>> cbuRates(String date) {
    return _guard(() => _remote.cbuRates(date));
  }
}
