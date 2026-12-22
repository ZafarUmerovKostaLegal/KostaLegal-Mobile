import 'package:get_it/get_it.dart';

import '../../../features/accounting/data/accounting_repository_impl.dart';
import '../../../features/accounting/domain/accounting_repository.dart';
import '../../../features/admin/data/admin_repository_impl.dart';
import '../../../features/admin/domain/admin_repository.dart';
import '../../../features/attendance/data/attendance_remote_data_source.dart';
import '../../../features/attendance/data/attendance_repository_impl.dart';
import '../../../features/attendance/domain/repositories/attendance_repository.dart';
import '../../../features/attendance/presentation/bloc/attendance_bloc.dart';
import '../../../features/contacts/data/contacts_repository_impl.dart';
import '../../../features/contacts/domain/contacts_repository.dart';
import '../../../features/expenses/data/datasources/expenses_remote_data_source.dart';
import '../../../features/expenses/data/repositories/expenses_repository_impl.dart';
import '../../../features/expenses/domain/repositories/expenses_repository.dart';
import '../../../features/expenses/presentation/bloc/expenses_bloc.dart';
import '../../../features/inventory/data/inventory_exporter_impl.dart';
import '../../../features/inventory/data/inventory_repository_impl.dart';
import '../../../features/inventory/domain/inventory_repository.dart';
import '../../../features/tickets/data/tickets_remote_data_source.dart';
import '../../../features/tickets/data/tickets_repository_impl.dart';
import '../../../features/tickets/domain/repositories/tickets_repository.dart';
import '../../../features/tickets/presentation/bloc/ticket_detail_bloc.dart';
import '../../../features/tickets/presentation/bloc/tickets_list_bloc.dart';
import '../../../features/todo/data/todo_repository_impl.dart';
import '../../../features/todo/domain/todo_repository.dart';
import '../../../features/vacation/data/vacation_repository_impl.dart';
import '../../../features/vacation/domain/repositories/vacation_repository.dart';

void registerAttendance(GetIt container) {
  container.registerLazySingleton<AttendanceRemoteDataSource>(
    () => AttendanceRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<AttendanceRepository>(
    () => AttendanceRepositoryImpl(remote: container()),
  );
  container.registerFactory(() => AttendanceBloc(repository: container()));
}

void registerExpenses(GetIt container) {
  container.registerLazySingleton<ExpensesRemoteDataSource>(
    () => ExpensesRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<ExpensesRepository>(
    () => ExpensesRepositoryImpl(remote: container()),
  );
  container.registerFactory(() => ExpensesBloc(repository: container()));
}

void registerTickets(GetIt container) {
  container.registerLazySingleton<TicketsRemoteDataSource>(
    () => TicketsRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<TicketsRepository>(
    () => TicketsRepositoryImpl(remote: container()),
  );
  container.registerFactory(() => TicketsListBloc(repository: container()));
  container.registerFactory(() => TicketDetailBloc(repository: container()));
}

void registerVacation(GetIt container) {
  container.registerLazySingleton<VacationRepository>(
    () => VacationRepositoryImpl(apiClient: container()),
  );
}

void registerTodo(GetIt container) {
  container.registerLazySingleton<TodoRepository>(
    () => TodoRepositoryImpl(apiClient: container(), preferences: container()),
  );
}

void registerInventory(GetIt container) {
  container.registerLazySingleton<InventoryRepository>(
    () => InventoryRepositoryImpl(apiClient: container()),
  );
  container.registerLazySingleton<InventoryExporter>(InventoryExporterImpl.new);
}

void registerContacts(GetIt container) {
  container.registerLazySingleton<ContactsRepository>(
    () => ContactsRepositoryImpl(apiClient: container()),
  );
}

void registerAdmin(GetIt container) {
  container.registerLazySingleton<AdminRepository>(
    () => AdminRepositoryImpl(apiClient: container()),
  );
}

void registerAccounting(GetIt container) {
  container.registerLazySingleton<AccountingRepository>(
    () => AccountingRepositoryImpl(apiClient: container()),
  );
}
