import 'dart:isolate';

import 'package:dartz/dartz.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/expense.dart';
import '../../domain/expense_report.dart';
import '../../domain/repositories/expense_report_repository.dart';
import '../datasources/expenses_remote_data_source.dart';
import '../export/expense_report_xlsx.dart';
import '../models/expense_json.dart';

const expenseReportPageSize = 200;

class ExpenseReportRepositoryImpl implements ExpenseReportRepository {
  ExpenseReportRepositoryImpl({
    required ExpensesRemoteDataSource remote,
    required ApiClient apiClient,
    required SharedPreferences preferences,
    DateTime Function()? clock,
  }) : _remote = remote,
       _api = apiClient,
       _preferences = preferences,
       _clock = clock ?? DateTime.now;

  final ExpensesRemoteDataSource _remote;
  final ApiClient _api;
  final SharedPreferences _preferences;
  final DateTime Function() _clock;

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Right(await run());
    } on AuthException catch (e) {
      return Left(AuthFailure(e.message));
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (_) {
      return const Left(ServerFailure());
    }
  }

  @override
  Future<Either<Failure, List<Expense>>> loadAll(
    List<ExpensesListQuery> queries,
  ) => _guard(() async {
    final lists = await Future.wait(queries.map(_allPages));
    final byId = {
      for (final list in lists)
        for (final e in list) e.id: e,
    };
    return byId.values.toList()..sort((a, b) {
      final byDate = (b.date ?? DateTime(0)).compareTo(a.date ?? DateTime(0));
      return byDate != 0
          ? byDate
          : (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
    });
  });

  Future<Iterable<Expense>> _allPages(ExpensesListQuery query) async {
    final byId = <String, Expense>{};
    for (var skip = 0; ; skip += expenseReportPageSize) {
      final page = await _remote.listPage(
        query.page(skip: skip, limit: expenseReportPageSize),
      );
      final known = byId.length;
      for (final e in page.items) {
        byId[e.id] = e;
      }
      if (page.items.length < expenseReportPageSize || byId.length == known) {
        return byId.values;
      }
    }
  }

  String _key(ExpenseReportScope scope) =>
      'expense_report_columns_${scope.name}';

  @override
  Set<ExpenseReportColumn> columns(ExpenseReportScope scope) =>
      ExpenseReportColumn.parse(_preferences.getStringList(_key(scope)), scope);

  @override
  Future<void> saveColumns(
    ExpenseReportScope scope,
    Set<ExpenseReportColumn> columns,
  ) => _preferences.setStringList(_key(scope), [
    for (final c in columns) c.name,
  ]);

  Future<ExpenseProjectLabels> _projects() async {
    try {
      final res = await _api.get(
        '/api/v1/time-tracking/projects-for-expenses',
        queryParameters: {'includeArchived': 'true'},
      );
      return decodeExpenseProjectLabels(res.body);
    } on AuthException {
      rethrow;
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<Either<Failure, ExpenseReportFile>> fullReport(
    ExpenseReportDocument document,
  ) => _guard(() async {
    final projects = await _projects();
    final now = _clock();
    return ExpenseReportFile(
      name: 'expense-report-${expenseIsoDate(now)}.xlsx',
      bytes: await Isolate.run(
        () => buildExpenseReportXlsx(document, projects, now),
      ),
    );
  });

  @override
  Future<Either<Failure, ExpenseReportFile>> tableReport(
    ExpenseReportDocument document,
  ) => _guard(() async {
    final projects = await _projects();
    return ExpenseReportFile(
      name: 'expenses-table-${expenseIsoDate(_clock())}.xlsx',
      bytes: await Isolate.run(() => buildExpenseTableXlsx(document, projects)),
    );
  });
}
