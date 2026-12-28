import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_form.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expense_form_cubit.dart';

import 'expenses_test_support.dart';

const bill = (path: '/bill.pdf', name: 'bill.pdf', size: 10);
const receipt = (path: '/check.pdf', name: 'check.pdf', size: 10);

void main() {
  late FakeExpensesRepository repository;
  setUp(() => repository = FakeExpensesRepository());

  Future<ExpenseFormCubit> open({
    ExpenseFormScope scope = ExpenseFormScope.company,
    Expense? expense,
  }) async {
    final cubit = ExpenseFormCubit(
      repository: repository,
      scope: scope,
      expense: expense,
      now: () => DateTime(2026, 12, 28),
    );
    addTearDown(cubit.close);
    await pumpEventQueue();
    return cubit;
  }

  void fill(ExpenseFormCubit cubit) => cubit
    ..setType('food')
    ..setDescription(' Обед ')
    ..setAmount('24 000')
    ..setPayment('transfer');

  test('an invalid form never reaches the server', () async {
    final cubit = await open();
    await cubit.save(submit: true);
    expect(cubit.state.errors, contains(ExpenseField.type));
    expect(cubit.state.done, isFalse);
    expect(repository.creates, isEmpty);
    cubit.setType('food');
    expect(cubit.state.errors, isNot(contains(ExpenseField.type)));
  });

  test(
    'a sent expense is created with the rate, files, then submitted',
    () async {
      final cubit = await open();
      fill(cubit);
      cubit
        ..addFiles(ExpenseFileKind.document, [bill])
        ..addFiles(ExpenseFileKind.receipt, [receipt]);
      await cubit.save(submit: true);
      final sent = repository.creates.single;
      expect(sent.amount, 24000);
      expect(sent.exchangeRate, 12000);
      expect(sent.description, 'Обед');
      expect(repository.uploads, [
        ('existing', 'bill.pdf', ExpenseFileKind.document),
        ('existing', 'check.pdf', ExpenseFileKind.receipt),
      ]);
      expect(repository.actions.single.$2, ExpenseAction.submit);
      expect(cubit.state.done, isTrue);
    },
  );

  test('a retry after a failed upload does not create a second one', () async {
    final cubit = await open();
    fill(cubit);
    cubit.addFiles(ExpenseFileKind.document, [bill]);
    repository.uploadFailure = const ServerFailure('нет сети');
    await cubit.save(submit: false);
    expect(cubit.state.done, isFalse);
    expect(cubit.state.error, contains('«bill.pdf» не загрузился'));
    expect(cubit.state.saved, isNotNull);

    repository.uploadFailure = null;
    await cubit.save(submit: false);
    expect(repository.creates, hasLength(1));
    expect(repository.updates, isEmpty);
    expect(cubit.state.done, isTrue);
    expect(repository.actions, isEmpty);
  });

  test(
    'a changed form after a partial save updates the same expense',
    () async {
      final cubit = await open();
      fill(cubit);
      repository.onAction = (_, _, _) async =>
          const Left(ServerFailure('лимит'));
      await cubit.save(submit: true);
      expect(cubit.state.error, contains('отправить не удалось: лимит'));
      cubit.setAmount('100');
      repository.onAction = null;
      await cubit.save(submit: true);
      expect(repository.creates, hasLength(1));
      expect(repository.updates.single.$1, 'existing');
      expect(repository.updates.single.$2.amount, 100);
    },
  );

  test('a partner expense is approved at once and is not submitted', () async {
    repository.people = const [ExpensePerson(id: 7, name: 'Анна')];
    repository.onCreate = (_) async =>
        Right(draft.copyWith(status: ExpenseStatus.approved));
    final cubit = await open(scope: ExpenseFormScope.partner);
    expect(cubit.state.partners.items, hasLength(1));
    cubit
      ..setSubtype('partner_fuel')
      ..setPartner(7)
      ..setDescription('Бензин')
      ..setAmount('10')
      ..setPayment('transfer');
    await cubit.save(submit: true);
    expect(repository.creates.single.partnerUserId, 7);
    expect(repository.actions, isEmpty);
    expect(cubit.state.done, isTrue);
  });

  test('project brings its client and categories', () async {
    repository
      ..projectList = const [
        ExpenseProjectOption(id: 'p', name: 'Суд', client: 'Альфа'),
      ]
      ..categories = const [ExpenseCategoryOption(id: 'c', name: 'Пошлина')];
    final cubit = await open(scope: ExpenseFormScope.client);
    cubit
      ..setReimbursable(true)
      ..setProject(cubit.state.projects.items.single);
    await pumpEventQueue();
    expect(cubit.state.values.vendor, 'Альфа');
    expect(cubit.state.categories.items.single.name, 'Пошлина');
    cubit.setCategory('c');
    cubit.setProject(null);
    await pumpEventQueue();
    expect(cubit.state.values.categoryId, isNull);
    expect(cubit.state.categories.items, isEmpty);
  });

  test('the rate follows the date and can be retried', () async {
    repository.ratesFailure = const NetworkFailure('ЦБ не отвечает');
    final cubit = await open();
    expect(cubit.state.ratesError, 'ЦБ не отвечает');
    fill(cubit);
    await cubit.save(submit: false);
    expect(cubit.state.errors, {ExpenseField.rate: 'ЦБ не отвечает'});
    repository.ratesFailure = null;
    cubit.setDate(DateTime(2026, 12, 1));
    await pumpEventQueue();
    expect(repository.rateDates, ['2026-12-28', '2026-12-01']);
    expect(cubit.state.errors, isEmpty);
    expect(cubit.state.values.uzsPerUsd, 12000);
  });

  test('no more than ten files', () async {
    final cubit = await open();
    cubit.addFiles(ExpenseFileKind.document, List.filled(12, bill));
    expect(cubit.state.documents, hasLength(10));
    expect(cubit.state.error, 'К расходу можно прикрепить не больше 10 файлов');
    cubit.removeFile(ExpenseFileKind.document, bill);
    expect(cubit.state.documents, hasLength(9));
    expect(cubit.state.error, isNull);
  });
}
