import 'package:get_it/get_it.dart';

import '../../../features/file_manager/data/disk_repository_impl.dart';
import '../../../features/file_manager/data/file_contents_impl.dart';
import '../../../features/file_manager/data/file_uploads_impl.dart';
import '../../../features/file_manager/data/files_access_repository_impl.dart';
import '../../../features/file_manager/data/files_admin_repository_impl.dart';
import '../../../features/file_manager/data/matters_repository_impl.dart';
import '../../../features/file_manager/domain/file_repository.dart';
import '../../../features/file_manager/domain/files_admin_repository.dart';
import '../../../features/file_manager/presentation/bloc/uploads_cubit.dart';
import '../../../features/hr/data/hr_repository_impl.dart';
import '../../../features/hr/domain/hr_repository.dart';
import '../../../features/it_security/data/security_reports_impl.dart';
import '../../../features/it_security/data/security_repository_impl.dart';
import '../../../features/it_security/data/security_user_store.dart';
import '../../../features/it_security/domain/security_repository.dart';
import '../../../features/accounting/data/accounting_repository_impl.dart';
import '../../../features/accounting/domain/accounting_repository.dart';
import '../../../features/admin/data/admin_repository_impl.dart';
import '../../../features/admin/domain/admin_repository.dart';
import '../../../features/attendance/data/attendance_exporter_impl.dart';
import '../../../features/attendance/data/attendance_markers_repository_impl.dart';
import '../../../features/attendance/data/attendance_remote_data_source.dart';
import '../../../features/attendance/data/attendance_repository_impl.dart';
import '../../../features/attendance/data/camera_repository_impl.dart';
import '../../../features/attendance/domain/repositories/attendance_exporter.dart';
import '../../../features/attendance/domain/repositories/attendance_markers_repository.dart';
import '../../../features/attendance/domain/repositories/attendance_repository.dart';
import '../../../features/attendance/domain/repositories/camera_repository.dart';
import '../../../features/attendance/presentation/bloc/attendance_bloc.dart';
import '../../../features/call_schedule/data/call_repository_impl.dart';
import '../../../features/call_schedule/domain/call_repository.dart';
import '../../../features/contacts/data/contacts_repository_impl.dart';
import '../../../features/contacts/domain/contacts_repository.dart';
import '../../../features/correspondence/data/corr_repository_impl.dart';
import '../../../features/correspondence/domain/corr_repository.dart';
import '../../../features/legal_hub/data/hub_repository_impl.dart';
import '../../../features/legal_hub/domain/hub_repository.dart';
import '../../../features/expenses/data/datasources/expenses_remote_data_source.dart';
import '../../../features/expenses/data/repositories/expenses_repository_impl.dart';
import '../../../features/expenses/data/repositories/expense_report_repository_impl.dart';
import '../../../features/expenses/domain/repositories/expense_report_repository.dart';
import '../../../features/expenses/domain/repositories/expenses_repository.dart';
import '../../../features/expenses/presentation/bloc/expenses_bloc.dart';
import '../../../features/inventory/data/inventory_exporter_impl.dart';
import '../../../features/inventory/data/inventory_repository_impl.dart';
import '../../../features/inventory/domain/inventory_repository.dart';
import '../../../features/tickets/data/tickets_live_client.dart';
import '../../../features/tickets/data/tickets_remote_data_source.dart';
import '../../../features/tickets/data/tickets_repository_impl.dart';
import '../../../features/tickets/domain/repositories/tickets_live.dart';
import '../../../features/tickets/domain/repositories/tickets_repository.dart';
import '../../../features/tickets/presentation/bloc/ticket_detail_bloc.dart';
import '../../../features/tickets/presentation/bloc/tickets_list_bloc.dart';
import '../../../features/todo/data/todo_repository_impl.dart';
import '../../../features/todo/domain/todo_repository.dart';
import '../../../features/vacation/data/vacation_repository_impl.dart';
import '../../../features/vacation/data/vacation_schedule_repository_impl.dart';
import '../../../features/vacation/domain/repositories/vacation_repository.dart';
import '../../../features/vacation/domain/repositories/vacation_schedule_repository.dart';
import '../../config/api_config.dart';
import '../../network/session_token_access.dart';

void registerAttendance(GetIt container) {
  container.registerLazySingleton<AttendanceRemoteDataSource>(
    () => AttendanceRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<AttendanceRepository>(
    () => AttendanceRepositoryImpl(remote: container()),
  );
  container.registerLazySingleton<CameraRepository>(
    () => CameraRepositoryImpl(apiClient: container()),
  );
  container.registerLazySingleton<AttendanceMarkersRepository>(
    () => AttendanceMarkersRepositoryImpl(apiClient: container()),
  );
  container.registerLazySingleton<AttendanceExporter>(
    () => AttendanceExporterImpl(remote: container()),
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
  container.registerLazySingleton<ExpenseReportRepository>(
    () => ExpenseReportRepositoryImpl(
      remote: container(),
      apiClient: container(),
      preferences: container(),
    ),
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
  container.registerLazySingleton<TicketsLive>(
    () => TicketsLiveClient(
      readAccessToken: container<SessionTokenAccess>().readAccessToken,
      gateway: () => Uri.parse(ApiConfig.gatewayBase),
    ),
  );
  container.registerFactory(
    () => TicketsListBloc(repository: container(), live: container()),
  );
  container.registerFactory(
    () => TicketDetailBloc(repository: container(), live: container()),
  );
}

void registerVacation(GetIt container) {
  container.registerLazySingleton<VacationRepository>(
    () => VacationRepositoryImpl(apiClient: container()),
  );
  container.registerLazySingleton<VacationScheduleRepository>(
    () => VacationScheduleRepositoryImpl(apiClient: container()),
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

void registerCallSchedule(GetIt container) {
  container.registerLazySingleton<CallRepository>(
    () => CallRepositoryImpl(apiClient: container()),
  );
}

void registerLegalHub(GetIt container) {
  container.registerLazySingleton<HubRepository>(
    () => HubRepositoryImpl(apiClient: container()),
  );
}

void registerFileManager(GetIt container) {
  container
    ..registerLazySingleton<DiskRepository>(
      () => DiskRepositoryImpl(apiClient: container()),
    )
    ..registerLazySingleton<FilesAccessRepository>(
      () => FilesAccessRepositoryImpl(apiClient: container()),
    )
    ..registerLazySingleton<FilesAdminRepository>(
      () => FilesAdminRepositoryImpl(apiClient: container()),
    )
    ..registerLazySingleton<MattersRepository>(
      () => MattersRepositoryImpl(apiClient: container()),
    )
    ..registerLazySingleton<FileContents>(
      () => FileContentsImpl(apiClient: container()),
    )
    ..registerLazySingleton<FileUploads>(
      () => FileUploadsImpl(apiClient: container()),
    )
    ..registerLazySingleton<UploadsCubit>(
      () => UploadsCubit(uploads: container()),
      dispose: (cubit) => cubit.close(),
    );
}

void registerHr(GetIt container) {
  container.registerLazySingleton<HrRepository>(
    () => HrRepositoryImpl(apiClient: container()),
  );
}

void registerItSecurity(GetIt container) {
  container
    ..registerLazySingleton<SecurityRepository>(
      () => SecurityRepositoryImpl(apiClient: container()),
    )
    ..registerLazySingleton<SecurityUserStore>(
      () => SecurityUserPrefs(container()),
    )
    ..registerLazySingleton<SecurityReports>(SecurityReportsImpl.new);
}

void registerCorrespondence(GetIt container) {
  container.registerLazySingleton<CorrRepository>(
    () => CorrRepositoryImpl(apiClient: container()),
  );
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
