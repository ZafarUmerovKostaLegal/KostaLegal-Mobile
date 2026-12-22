import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../accounting/domain/accounting_repository.dart';
import '../expenses/domain/repositories/expenses_repository.dart';
import 'domain/repositories/time_tracking_repository.dart';
import 'domain/repositories/tt_admin_repositories.dart';
import 'domain/repositories/tt_invoices_repository.dart';
import 'domain/repositories/tt_report_prefs.dart';
import 'domain/repositories/tt_settings_repository.dart';
import 'presentation/tt_outlook_calendar_controller.dart';

class TimeTrackingRouteDependencies {
  const TimeTrackingRouteDependencies({
    required this.reports,
    required this.overview,
    required this.tracking,
    required this.settings,
    required this.expenses,
    required this.invoices,
    required this.registry,
    this.reportPrefs,
    this.outlook,
  });

  final TtReportsRepository reports;
  final TtOverviewRepository overview;
  final TimeTrackingRepository tracking;
  final TtSettingsRepository settings;
  final ExpensesRepository expenses;
  final TtInvoicesRepository invoices;
  final AccountingRepository registry;
  final TtReportPrefs? reportPrefs;
  final TtOutlookCalendarController? outlook;

  static TimeTrackingRouteDependencies of(BuildContext context) =>
      context.read<TimeTrackingRouteDependencies>();
}
