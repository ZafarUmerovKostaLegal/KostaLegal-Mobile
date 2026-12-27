import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/expenses/data/datasources/expenses_remote_data_source.dart';
import 'package:kosta_legal/features/expenses/data/repositories/expense_report_repository_impl.dart';
import 'package:kosta_legal/features/expenses/domain/corporate_card.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_report.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expense_report_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'test-token';

  @override
  Future<void> deleteAccessToken() async {}
}

Future<ExpenseReportRepositoryImpl> _repository(
  Future<http.Response> Function(http.Request) handler,
) async {
  final api = ApiClient(
    sessionTokens: _Tokens(),
    gatewayBase: () => 'https://example.test',
    httpClient: MockClient(handler),
  );
  return ExpenseReportRepositoryImpl(
    remote: ExpensesRemoteDataSourceImpl(apiClient: api),
    apiClient: api,
    preferences: await SharedPreferences.getInstance(),
    clock: () => DateTime(2026, 3, 9),
  );
}

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, String> _parts(List<int> bytes) => {
  for (final file in ZipDecoder().decodeBytes(bytes))
    file.name: utf8.decode(file.content as List<int>),
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('loads every page, drops duplicates and sorts by date', () async {
    final skips = <String?>[];
    final all = [
      for (var i = 0; i < 250; i++)
        {
          'id': 'e$i',
          'amountUzs': 1,
          'status': 'paid',
          'expenseDate': i == 240 ? '2026-05-01' : '2026-01-01',
        },
    ];
    final repo = await _repository((request) async {
      final q = request.url.queryParameters;
      skips.add(q['skip']);
      expect(q['limit'], '200');
      expect(q['sortBy'], 'createdAt');
      final skip = int.parse(q['skip']!);
      return _json({
        'items': [...all.skip(skip).take(200), if (skip > 0) all.first],
        'total': 250,
      });
    });
    final rows = (await repo.loadAll([
      expenseReportQuery(
        ExpenseReportScope.company,
        const ExpenseReportRange(),
      ),
    ])).getOrElse(() => fail('rows'));
    expect(skips, ['0', '200']);
    expect(rows, hasLength(250));
    expect(rows.first.id, 'e240');
  });

  test('stops when the server keeps returning the same page', () async {
    var calls = 0;
    final repo = await _repository((_) async {
      calls++;
      return _json({
        'items': [
          for (var i = 0; i < 200; i++) {'id': 'e$i', 'amountUzs': 1},
        ],
      });
    });
    final rows = (await repo.loadAll(const [
      ExpensesListQuery(),
    ])).getOrElse(() => fail('rows'));
    expect(rows, hasLength(200));
    expect(calls, 2);
  });

  test('card sources are merged by id and carry both people', () async {
    final seen = <String>[];
    final repo = await _repository((request) async {
      final q = request.url.queryParameters;
      seen.add(q['paymentMethod'] ?? q['expenseType']!);
      return _json({
        'items': [
          {
            'id': 'same',
            'amountUzs': '10',
            'partnerUserId': 5,
            'partnerUser': {
              'id': 5,
              'displayName': 'Хасанов Н',
              'email': 'h@x',
            },
            'createdBy': {'id': 2, 'displayName': 'Автор', 'email': 'a@x'},
            'businessPurpose': 'Встреча',
            'createdAt': '2026-02-01T10:00:00',
          },
        ],
        'total': 1,
      });
    });
    final rows = (await repo.loadAll(
      corporateCardQueries,
    )).getOrElse(() => fail('rows'));
    expect(seen.toSet(), {'card', 'partner_expense', 'company_expense'});
    final e = rows.single;
    expect(e.partnerName, 'Хасанов Н');
    expect(e.partnerEmail, 'h@x');
    expect(e.partnerUserId, 5);
    expect(e.authorEmail, 'a@x');
    expect(e.businessPurpose, 'Встреча');
    expect(e.createdAt, DateTime(2026, 2, 1, 10));
  });

  test('one failed source fails the whole load', () async {
    final repo = await _repository(
      (request) async =>
          request.url.queryParameters['expenseType'] == 'company_expense'
          ? http.Response('{"detail":"boom"}', 500)
          : _json({'items': [], 'total': 0}),
    );
    expect((await repo.loadAll(corporateCardQueries)).isLeft(), isTrue);
  });

  test('columns are remembered per scope', () async {
    final repo = await _repository((_) async => _json([]));
    await repo.saveColumns(ExpenseReportScope.partner, {
      ExpenseReportColumn.vendor,
    });
    expect(repo.columns(ExpenseReportScope.partner), {
      ExpenseReportColumn.vendor,
    });
    expect(
      repo.columns(ExpenseReportScope.company),
      ExpenseReportColumn.defaults(ExpenseReportScope.company),
    );
  });

  group('excel', () {
    final document = ExpenseReportDocument(
      title: 'Отчёт <A&B>',
      range: ExpenseReportRange(from: DateTime(2026), to: DateTime(2026, 3, 9)),
      loaded: 3,
      rows: [
        expense(
          '1',
          amount: 1500,
          usd: 0.12,
          description: 'Такси & парковка',
          projectId: 'p',
          date: DateTime(2026, 2, 1),
        ),
        expense('2', amount: 500, type: 'food', reimbursable: true),
      ],
      columns: const {
        ExpenseReportColumn.amountUzs,
        ExpenseReportColumn.client,
      },
    );
    Future<http.Response> projects(http.Request request) async {
      expect(request.url.path, '/api/v1/time-tracking/projects-for-expenses');
      expect(request.url.queryParameters['includeArchived'], 'true');
      return _json([
        {'id': 'p', 'name': 'Сделка', 'clientName': 'Masdar'},
      ]);
    }

    test('full report has data, totals with formulas and a summary', () async {
      final repo = await _repository(projects);
      final file = (await repo.fullReport(
        document,
      )).getOrElse(() => fail('file'));
      expect(file.name, 'expense-report-2026-03-09.xlsx');
      final parts = _parts(file.bytes);
      final sheet = parts['xl/worksheets/sheet1.xml']!;
      expect(sheet, contains('ОТЧЁТ &lt;A&amp;B&gt;'));
      expect(sheet, contains('Такси &amp; парковка'));
      expect(sheet, contains('Masdar'));
      expect(sheet, contains('Сделка'));
      expect(sheet, contains('<f>SUM(H6:H7)</f><v>2000.0</v>'));
      expect(sheet, contains('ref="A8:G8"'));
      expect(sheet, contains('A&amp;&amp;B'));
      final summary = parts['xl/worksheets/sheet2.xml']!;
      expect(summary, contains('По статусу / By status'));
      expect(summary, contains('Питание'));
      expect(
        parts['xl/workbook.xml'],
        allOf(contains('Отчёт (Report)'), contains('Сводка (Summary)')),
      );
    });

    test('custom table keeps only chosen columns', () async {
      final repo = await _repository(projects);
      final file = (await repo.tableReport(
        document,
      )).getOrElse(() => fail('file'));
      expect(file.name, 'expenses-table-2026-03-09.xlsx');
      final sheet = _parts(file.bytes)['xl/worksheets/sheet1.xml']!;
      expect(sheet, contains('Сумма, UZS'));
      expect(sheet, contains('Клиент'));
      expect(sheet, contains('<v>1500.0</v>'));
      expect(sheet, isNot(contains('Такси')));
      expect(sheet, contains('<autoFilter ref="A4:B4"/>'));
    });

    test('a missing project directory does not block the export', () async {
      final repo = await _repository((_) async => http.Response('{}', 503));
      final file = await repo.fullReport(document);
      expect(file.isRight(), isTrue);
    });
  });
}
