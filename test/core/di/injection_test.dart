import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:kosta_legal/core/di/injection.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/admin/domain/admin_repository.dart';
import 'package:kosta_legal/features/attendance/presentation/bloc/attendance_bloc.dart';
import 'package:kosta_legal/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_repository.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_bloc.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_repository.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/bloc/kosta_daily_bloc.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/ticket_detail_bloc.dart';
import 'package:kosta_legal/features/tickets/presentation/bloc/tickets_list_bloc.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_admin_repositories.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_combined_templates.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_invoice_printer.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/timesheet_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'feature factories are scoped to a single application container',
    () async {
      SharedPreferences.setMockInitialValues({});
      final container = GetIt.asNewInstance();
      addTearDown(container.reset);
      await initDependencies(container: container);

      const viewer = User(
        id: 5,
        email: 'viewer@example.test',
        displayName: 'Viewer',
      );
      final timesheet = container<TimesheetBloc>(param1: viewer);
      final anonymousTimesheet = container<TimesheetBloc>();
      final auth = container<AuthBloc>();
      final newAuth = container<AuthBloc>();
      final blocs = [
        auth,
        newAuth,
        timesheet,
        anonymousTimesheet,
        container<AttendanceBloc>(),
        container<ExpensesBloc>(),
        container<KostaDailyBloc>(),
        container<TicketsListBloc>(),
        container<TicketDetailBloc>(),
      ];
      addTearDown(() async {
        for (final bloc in blocs) {
          await bloc.close();
        }
      });

      expect(container<TtInvoicePrinter>(), isNotNull);
      expect(container<TtCombinedTemplates>().read(), isEmpty);
      expect(newAuth, isNot(same(auth)));
      expect(timesheet.viewer, same(viewer));
      expect(anonymousTimesheet.viewer, isNull);
      expect(
        container<SessionTokenAccess>(),
        same(container<AuthLocalDataSource>()),
      );
      expect(
        container<TtReportsRepository>(),
        same(container<TtOverviewRepository>()),
      );
      expect(
        container<InventoryRepository>(),
        same(container<InventoryRepository>()),
      );
      expect(
        container<ContactsRepository>(),
        same(container<ContactsRepository>()),
      );
      expect(container<AdminRepository>(), same(container<AdminRepository>()));
      expect(container<InventoryExporter>(), isNotNull);
      expect(sl.isRegistered<AuthBloc>(), isFalse);
    },
  );
}
