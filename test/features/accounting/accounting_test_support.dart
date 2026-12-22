import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/accounting/domain/accounting_repository.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';

const sampleRows = <RegistryRow>[
  {
    'id': '1',
    'seqNo': '41',
    'billedTo': 'Masdar Clean Energy',
    'currency': 'USD',
    'amount': '12500',
    'details': 'Сопровождение сделки',
    'partner': 'AAA',
    'issueDate': '02.12.2026',
    'clientNumber': 'KL-2026-041',
    'statusNote': 'Выставлен',
    'balance': '12500',
  },
  {
    'id': '2',
    'seqNo': '40',
    'billedTo': 'ACWA Power',
    'currency': 'EUR',
    'amount': '8400',
    'details': 'Due diligence',
    'partner': 'VGB',
    'issueDate': '28.11.2026',
    'clientNumber': 'KL-2026-040',
    'statusNote': 'Оплачен',
  },
  {
    'id': '3',
    'seqNo': '39',
    'billedTo': 'Nur Kashkadarya',
    'currency': 'USD',
    'amount': '3200',
    'details': 'Устав',
    'partner': 'MAD',
    'issueDate': '14.10.2026',
    'clientNumber': 'KL-2026-039',
    'statusNote': 'Черновик',
  },
];

class FakeAccountingRepository implements AccountingRepository {
  FakeAccountingRepository({
    Map<String, List<RegistryRow>>? sheets,
    this.years = const [],
    this.yearsError,
  }) : sheets = sheets ?? {'2026': sampleRows};

  final Map<String, List<RegistryRow>> sheets;
  final List<RegistryYear> years;
  final Object? yearsError;
  final Map<String, Object> sheetErrors = {};
  final Map<String, Completer<void>> gates = {};
  final List<String> requested = [];

  @override
  Future<List<RegistryYear>> registryYears() async {
    if (yearsError != null) throw yearsError!;
    return years;
  }

  @override
  Future<RegistrySheet> registrySheet(String year) async {
    requested.add(year);
    final gate = gates[year];
    if (gate != null) await gate.future;
    final error = sheetErrors[year];
    if (error != null) throw error;
    return RegistrySheet(
      year: year,
      sheetName: registrySheetName(year),
      mode: year == registrySystemYear
          ? RegistrySheetMode.system
          : RegistrySheetMode.active,
      rows: sheets[year] ?? const [],
    );
  }

  final List<Object?> edits = [];
  Object? editError;

  void _edit(List<Object?> call) {
    if (editError case final error?) throw error;
    edits.add(call);
  }

  @override
  Future<void> createRow(RegistryRow row) async => _edit(['create', row]);

  @override
  Future<void> patchRow(String id, RegistryRow changes) async =>
      _edit(['patch', id, changes]);

  @override
  Future<void> saveClientName(List<String> invoiceIds, String name) async =>
      _edit(['name', invoiceIds, name]);
}

Widget accountingFrame(Widget body) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: body),
);

void usePhoneView(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844) * 2;
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}
