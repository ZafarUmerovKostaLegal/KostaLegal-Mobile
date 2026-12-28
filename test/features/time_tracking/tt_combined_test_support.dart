import 'package:kosta_legal/features/time_tracking/domain/entities/tt_combined_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_firm_bank.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_invoice_print_options.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_combined_templates.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_invoice_printer.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_combined_logic.dart';

const alphaProject = TtInvoiceProject(
  id: 'p1',
  clientId: 'k1',
  name: 'Сделка Альфа',
  currency: 'USD',
);
const retainerProject = TtInvoiceProject(
  id: 'p2',
  clientId: 'k2',
  name: 'Абонентское сопровождение',
  currency: 'USD',
);

TtUnbilledTime unbilled(
  String id, {
  double hours = 2,
  double amount = 400,
  String currency = 'USD',
  int userId = 1,
  String date = '2026-12-10',
  String task = 'Drafting',
  String description = 'Share purchase agreement',
  double? billable,
  bool flat = false,
}) => TtUnbilledTime(
  id: id,
  workDate: date,
  hours: hours,
  amount: amount,
  currency: currency,
  description: description,
  taskName: task,
  userId: userId,
  billableHours: billable,
  flatFee: flat,
);

const notary = TtUnbilledExpense(
  id: 'e1',
  date: '2026-12-12',
  amountUsd: 50,
  amountUzs: 600000,
  description: 'Нотариус',
);

const combinedStaff = [
  CombinedStaff(id: 1, name: 'Анна Партнёр', position: 'Partner'),
  CombinedStaff(
    id: 2,
    name: 'Борис Юрист',
    initials: 'BYU',
    position: 'Associate',
  ),
];

List<CombinedPack> samplePacks() => [
  CombinedPack(
    project: alphaProject,
    clientName: 'Акме Групп',
    time: [
      unbilled('t1', hours: 3, amount: 600),
      unbilled('t2', userId: 2, hours: 1.5, amount: 150, date: '2026-12-09'),
    ],
    expenses: const [notary],
  ),
  CombinedPack(
    project: retainerProject,
    clientName: 'Бета Инвест',
    time: [
      unbilled('t3', userId: 2, hours: 2.5, amount: 250),
      unbilled(
        't4',
        userId: 2,
        hours: 0.5,
        amount: 35,
        task: 'My mehnat registration',
      ),
    ],
  ),
];

CombinedReport sampleReport({
  CombinedLayout layout = CombinedLayout.merged,
  List<CombinedPack>? packs,
}) {
  final items = packs ?? samplePacks();
  return combinedReport(
    feeTitle: 'Fees for services in December 2026',
    currency: 'USD',
    layout: layout,
    packs: items,
    shares: combinedShares(items, CombinedAllocation.hours, 'USD'),
    staff: combinedStaff,
  );
}

class MemoryTemplates implements TtCombinedTemplates {
  MemoryTemplates([this.items = const []]);

  List<CombinedTemplate> items;
  Object? error;

  @override
  List<CombinedTemplate> read() => items;

  @override
  Future<void> write(List<CombinedTemplate> templates) async {
    if (error case final problem?) throw problem;
    items = templates;
  }
}

class FakePrinter implements TtInvoicePrinter {
  final invoices = <TtInvoice>[];
  final reports = <CombinedReport>[];
  final prints = <(InvoicePrintOptions?, InvoiceFileFormat)>[];
  List<FirmBank> bankList = const [];
  Object? error;

  TtReportFile _file(String name) {
    if (error case final problem?) throw problem;
    return TtReportFile(name: name, bytes: const [37, 80, 68, 70]);
  }

  @override
  Future<TtReportFile> invoice(
    TtInvoice invoice, {
    InvoicePrintOptions? options,
    InvoiceFileFormat format = InvoiceFileFormat.pdf,
  }) async {
    invoices.add(invoice);
    prints.add((options, format));
    return _file(
      format == InvoiceFileFormat.word ? 'Invoice.docx' : 'Invoice.pdf',
    );
  }

  @override
  Future<List<FirmBank>> firmBanks() async => bankList;

  @override
  Future<TtReportFile> report(CombinedReport report) async {
    reports.add(report);
    return _file('Combined_report.pdf');
  }
}
