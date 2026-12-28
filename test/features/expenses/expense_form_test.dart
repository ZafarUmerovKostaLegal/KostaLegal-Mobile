import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_form.dart';
import 'package:kosta_legal/features/expenses/domain/expense_money.dart';
import 'package:kosta_legal/features/expenses/domain/expense_permissions.dart';

final today = DateTime(2026, 12, 28, 15);
const rates = CbuRates(
  uzsPerUsd: 12077.29,
  uzsPerUnit: {'USD': 12077.29, 'EUR': 13000},
);

ExpenseFormValues ready() =>
    ExpenseFormValues.blank(ExpenseFormScope.company, today)
        .withRates(rates)
        .withType('food', today)
        .withDescription('Обед')
        .withAmount('50000')
        .withPayment('transfer');

Set<ExpenseField> problems(
  ExpenseFormValues v, {
  bool forSubmit = true,
  ExpenseFormFiles files = const ExpenseFormFiles(),
  int categories = 0,
}) => validateExpenseForm(
  v,
  forSubmit: forSubmit,
  today: today,
  files: files,
  categories: categories,
).keys.toSet();

void main() {
  test('money helpers', () {
    expect(parseExpenseMoney(' 12\u00a0345,50 '), 12345.5);
    expect(parseExpenseMoney('1e999'), isNull);
    expect(formatExpenseCard('86001234567890129999'), '8600 1234 5678 9012');
    expect(expenseCardProblem(''), 'Укажите номер карты для возмещения');
    expect(expenseCardProblem('8600'), 'Номер карты должен содержать 16 цифр');
    expect(expenseCardProblem('8600 1234 5678 9012'), isNull);
  });

  test('types depend on where the form is opened', () {
    Iterable<String> types(ExpenseFormScope scope, {bool own = false}) =>
        expenseFormTypes(scope: scope, canUseCompanyType: own).keys;
    expect(types(ExpenseFormScope.partner), ['partner_expense']);
    expect(types(ExpenseFormScope.client), ['client_expense']);
    expect(types(ExpenseFormScope.company), isNot(contains('company_expense')));
    expect(
      types(ExpenseFormScope.company, own: true),
      contains('company_expense'),
    );
    expect(
      expenseFormTypes(
        scope: ExpenseFormScope.company,
        canUseCompanyType: false,
        current: 'company_expense',
      ),
      contains('company_expense'),
    );
  });

  test('switching currency there and back keeps the exact sum', () {
    final usd = ready().withCurrency('USD');
    expect(usd.amount, '4.14');
    expect(usd.amountUzs, 50000);
    expect(usd.withCurrency('EUR').withCurrency('UZS').amount, '50000');
    expect(usd.withAmount('10').amountUzs, 120772.9);
    expect(usd.withAmount('4,14').amountUzs, 50000);
    expect(ready().equivalentUsd, 4.14);
  });

  test('a new date asks for a new rate and keeps what was typed', () {
    final typed = ready().withCurrency('USD').withAmount('100');
    final moved = typed.withDate(DateTime(2026, 12, 1));
    expect(moved.uzsPerUsd, isNull);
    expect(moved.amountUzs, 0);
    const other = CbuRates(uzsPerUsd: 10000, uzsPerUnit: {'USD': 10000});
    expect(moved.withRates(other).amount, '100');
    expect(moved.withRates(other).amountUzs, 1000000);
    final converted = ready()
        .withCurrency('USD')
        .withDate(DateTime(2026, 12, 1))
        .withRates(other);
    expect(converted.amount, '5.00');
    expect(converted.amountUzs, 50000);
  });

  test('an edited expense keeps its own rate until the date changes', () {
    final expense = Expense(
      id: 'e',
      amount: 24000,
      currency: 'UZS',
      status: ExpenseStatus.draft,
      description: 'x',
      date: DateTime(2026, 12, 1),
      exchangeRate: 12000,
    );
    final v = ExpenseFormValues.of(expense, today).withRates(rates);
    expect(v.uzsPerUsd, 12000);
    expect(v.withDate(today).withRates(rates).uzsPerUsd, 12077.29);
    final broken = ExpenseFormValues.of(
      Expense(
        id: 'e',
        amount: 24000,
        currency: 'UZS',
        status: ExpenseStatus.draft,
        description: 'x',
        date: DateTime(2026, 12, 1),
        exchangeRate: 1,
      ),
      today,
    );
    expect(broken.withRates(rates).uzsPerUsd, 12077.29);
  });

  test('leaving a type clears what belongs to it', () {
    const project = ExpenseProjectOption(id: 'p', name: 'P', client: 'Client');
    final client = ready()
        .withDate(DateTime(2026, 12, 1))
        .withType(clientExpenseType, today)
        .withRates(rates)
        .withReimbursable(true)
        .withProject(project)
        .withCategory('c');
    expect(client.date, DateTime(2026, 12, 28));
    expect(client.toInput().vendor, 'Client');
    expect(client.toInput().projectId, 'p');
    final food = client.withType('food', today);
    expect(food.projectId, isNull);
    expect(food.vendor, isEmpty);
    expect(client.withReimbursable(false).projectId, isNull);
    final partner = ready()
        .withType(partnerExpenseType, today)
        .withSubtype('partner_fuel')
        .withPartner(7);
    expect(partner.toInput().partnerUserId, 7);
    expect(partner.withType('food', today).partnerId, isNull);
    final cash = ready().withPayment('cash').withCard('8600 1234 5678 9012');
    expect(cash.toInput().reimbursementCardNumber, '8600123456789012');
    expect(cash.withPayment('card').card, isEmpty);
  });

  test('required fields', () {
    expect(problems(ExpenseFormValues.blank(ExpenseFormScope.company, today)), {
      ExpenseField.type,
      ExpenseField.description,
      ExpenseField.amount,
      ExpenseField.rate,
      ExpenseField.payment,
    });
    expect(problems(ready()), isEmpty);
    expect(problems(ready().withPayment('cash')), {ExpenseField.card});
    expect(problems(ready().withDate(DateTime(2027)).withRates(rates)), {
      ExpenseField.date,
    });
    expect(problems(ready().withCurrency('RUB')), {ExpenseField.rate});
    expect(problems(ready().withType(partnerExpenseType, today)), {
      ExpenseField.subtype,
    });
  });

  test('a reimbursable expense needs papers only to be sent', () {
    final client = ready()
        .withType(clientExpenseType, today)
        .withReimbursable(true);
    expect(problems(client, forSubmit: false), isEmpty);
    expect(problems(client), {ExpenseField.documents, ExpenseField.project});
    final chosen = client.withProject(
      const ExpenseProjectOption(id: 'p', name: 'P', client: 'C'),
    );
    const paper = ExpenseFormFiles(documents: 1);
    expect(problems(chosen, files: paper), isEmpty);
    expect(problems(chosen, files: paper, categories: 2), {
      ExpenseField.category,
    });
    final other = ready().withType('other', today).withReimbursable(true);
    expect(problems(other, files: paper), {ExpenseField.comment});
  });

  test('which files count as a payment document', () {
    const legacy = ExpenseAttachment(id: '1', name: 'a');
    const receipt = ExpenseAttachment(
      id: '2',
      name: 'b',
      kind: ExpenseFileKind.receipt,
    );
    expect(
      const ExpenseFormFiles(existing: [legacy]).hasPaymentDocument,
      isTrue,
    );
    expect(
      const ExpenseFormFiles(existing: [legacy, receipt]).hasPaymentDocument,
      isFalse,
    );
    expect(const ExpenseFormFiles(receipts: 1).hasPaymentDocument, isFalse);
    expect(problems(ready(), files: const ExpenseFormFiles(receipts: 11)), {
      ExpenseField.documents,
    });
  });

  test('the approval hint follows the limit', () {
    String? hint(double sum) => approvalRoutingHint(
      const ApprovalRouting(lowLimitUzs: 500),
      sum,
      (v) => v.toStringAsFixed(0),
    );
    expect(hint(0), startsWith('До 500 UZS включительно'));
    expect(hint(500), contains('малых расходов'));
    expect(hint(501), contains('обычным согласующим'));
    expect(approvalRoutingHint(null, 1, (_) => ''), isNull);
  });

  test('project search looks at name, code and client', () {
    const projects = [
      ExpenseProjectOption(id: '1', name: 'Суд', client: 'Альфа', code: 'A-1'),
      ExpenseProjectOption(id: '2', name: 'Налоги', client: 'Бета'),
    ];
    expect(searchExpenseProjects(projects, 'альфа суд').single.id, '1');
    expect(searchExpenseProjects(projects, 'a-1').single.id, '1');
    expect(searchExpenseProjects(projects, ''), hasLength(2));
  });

  test('who may touch the files', () {
    Expense expense(ExpenseStatus status) => Expense(
      id: 'e',
      amount: 1,
      currency: 'UZS',
      status: status,
      description: 'x',
      createdByUserId: 1,
    );
    const author = ExpenseViewer(id: 1, role: 'Сотрудник');
    const stranger = ExpenseViewer(id: 2, role: 'Сотрудник');
    const partner = ExpenseViewer(id: 3, role: 'Партнер');
    const document = ExpenseAttachment(
      id: 'd',
      name: 'd',
      kind: ExpenseFileKind.document,
    );
    const receipt = ExpenseAttachment(
      id: 'r',
      name: 'r',
      kind: ExpenseFileKind.receipt,
    );
    final paid = expense(ExpenseStatus.paid);
    expect(canUploadExpenseReceipt(paid, author), isTrue);
    expect(canUploadExpenseReceipt(paid, partner), isTrue);
    expect(canUploadExpenseReceipt(paid, stranger), isFalse);
    expect(
      canUploadExpenseReceipt(expense(ExpenseStatus.rejected), author),
      isFalse,
    );
    expect(canDeleteExpenseFile(paid, document, author), isTrue);
    expect(canDeleteExpenseFile(paid, receipt, partner), isTrue);
    expect(canDeleteExpenseFile(paid, document, partner), isFalse);
    expect(canDeleteExpenseFile(paid, receipt, stranger), isFalse);
    expect(
      canDeleteExpenseFile(expense(ExpenseStatus.withdrawn), receipt, author),
      isFalse,
    );
  });
}
