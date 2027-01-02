import 'package:get_it/get_it.dart';

import '../../../features/auth/domain/entities/user.dart';
import '../../../features/time_tracking/data/datasources/outlook_calendar_remote_data_source.dart';
import '../../../features/time_tracking/data/datasources/time_entries_remote_data_source.dart';
import '../../../features/time_tracking/data/datasources/timer_local_data_source.dart';
import '../../../features/time_tracking/data/datasources/tt_settings_remote_data_source.dart';
import '../../../features/time_tracking/data/export/tt_invoice_printer_impl.dart';
import '../../../features/time_tracking/data/repositories/time_tracking_repository_impl.dart';
import '../../../features/time_tracking/data/repositories/tt_admin_gateway.dart';
import '../../../features/time_tracking/data/repositories/tt_combined_templates_store.dart';
import '../../../features/time_tracking/data/repositories/tt_firm_banks_gateway.dart';
import '../../../features/time_tracking/data/repositories/tt_invoices_gateway.dart';
import '../../../features/time_tracking/data/repositories/tt_projects_gateway.dart';
import '../../../features/time_tracking/data/repositories/tt_report_prefs_store.dart';
import '../../../features/time_tracking/data/repositories/tt_settings_repository_impl.dart';
import '../../../features/time_tracking/data/repositories/tt_statistics_gateway.dart';
import '../../../features/time_tracking/data/repositories/reminder_marks_store.dart';
import '../../../features/time_tracking/domain/calendar_reminders.dart';
import '../../../features/time_tracking/domain/repositories/outlook_calendar_repository.dart';
import '../../../features/time_tracking/presentation/bloc/calendar_reminder_cubit.dart';
import '../../../features/time_tracking/presentation/outlook_time_request.dart';
import '../../../features/time_tracking/domain/repositories/time_tracking_repository.dart';
import '../../../features/time_tracking/domain/repositories/tt_admin_repositories.dart';
import '../../../features/time_tracking/domain/repositories/tt_combined_templates.dart';
import '../../../features/time_tracking/domain/repositories/tt_firm_banks_repository.dart';
import '../../../features/time_tracking/domain/repositories/tt_invoice_printer.dart';
import '../../../features/time_tracking/domain/repositories/tt_invoices_repository.dart';
import '../../../features/time_tracking/domain/repositories/tt_projects_repository.dart';
import '../../../features/time_tracking/domain/repositories/tt_report_prefs.dart';
import '../../../features/time_tracking/domain/repositories/tt_settings_repository.dart';
import '../../../features/time_tracking/domain/repositories/tt_statistics_repository.dart';
import '../../../features/time_tracking/domain/usecases/time_tracking_usecases.dart';
import '../../../features/time_tracking/presentation/bloc/timesheet_bloc.dart';
import '../../../features/time_tracking/presentation/projects_env.dart';
import '../../../features/time_tracking/presentation/tt_global_timer_controller.dart';
import '../../../features/time_tracking/presentation/tt_outlook_calendar_controller.dart';
import '../../../features/time_tracking/presentation/tt_timer_overlay_prefs.dart';
import '../../../features/time_tracking/presentation/tt_timer_pip_service.dart';
import '../../../features/time_tracking/presentation/tt_timer_reminder_platform.dart';
import '../../../features/time_tracking/presentation/tt_timer_reminder_service.dart';
import '../../../features/time_tracking/presentation/tt_timer_live_activity_service.dart';

void registerTimeTracking(GetIt container) {
  container.registerLazySingleton(() => TtAdminGateway(container()));
  container.registerLazySingleton<TtReportsRepository>(
    () => container<TtAdminGateway>(),
  );
  container.registerLazySingleton<TtOverviewRepository>(
    () => container<TtAdminGateway>(),
  );
  container.registerLazySingleton<TtInvoicesRepository>(
    () => TtInvoicesGateway(container()),
  );
  container.registerLazySingleton<TtFirmBanksRepository>(
    () => TtFirmBanksGateway(container()),
  );
  container.registerLazySingleton<TtCombinedTemplates>(
    () => TtCombinedTemplatesStore(container()),
  );
  container.registerLazySingleton<TtInvoicePrinter>(
    () => TtInvoicePrinterImpl(
      projects: container(),
      banks: container(),
      invoices: container(),
    ),
  );
  container.registerLazySingleton<TtReportPrefs>(
    () => TtReportPrefsStore(container()),
  );
  container.registerLazySingleton<TimeEntriesRemoteDataSource>(
    () => TimeEntriesRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<OutlookCalendarRepository>(
    () => OutlookCalendarRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton(
    () => TtOutlookCalendarController(remote: container()),
    dispose: (controller) => controller.dispose(),
  );
  container.registerLazySingleton(
    OutlookTimeRequest.new,
    dispose: (request) => request.dispose(),
  );
  container.registerLazySingleton<ReminderMarksRepository>(
    () => ReminderMarksStore(container()),
  );
  container.registerLazySingleton(
    () => CalendarReminderCubit(calendar: container(), marks: container()),
    dispose: (cubit) => cubit.close(),
  );
  container.registerLazySingleton<TtSettingsRemoteDataSource>(
    () => TtSettingsRemoteDataSourceImpl(apiClient: container()),
  );
  container.registerLazySingleton<TimerLocalDataSource>(
    TimerLocalDataSourceImpl.new,
  );
  container.registerLazySingleton<TimeTrackingRepository>(
    () => TimeTrackingRepositoryImpl(
      remote: container(),
      timerLocal: container(),
    ),
  );
  container.registerLazySingleton<TtProjectsRepository>(
    () => TtProjectsGateway(apiClient: container()),
  );
  container.registerLazySingleton(
    () => ProjectsEnv(
      repository: container(),
      admin: container(),
      contacts: container(),
      settings: container(),
    ),
  );
  container.registerLazySingleton<TtStatisticsRepository>(
    () => TtStatisticsGateway(container()),
  );
  container.registerLazySingleton<TtSettingsRepository>(
    () => TtSettingsRepositoryImpl(remote: container()),
  );
  container.registerLazySingleton(() => LoadTimesheetEntries(container()));
  container.registerLazySingleton(() => CreateTimeEntry(container()));
  container.registerLazySingleton(() => PatchTimeEntry(container()));
  container.registerLazySingleton(() => DeleteTimeEntry(container()));
  container.registerLazySingleton(() => PersistTimerStop(container()));
  container.registerLazySingleton(
    () => TtGlobalTimerController(
      repository: container(),
      persistTimerStop: container(),
    ),
    dispose: (controller) => controller.dispose(),
  );
  container.registerLazySingleton(() => TtTimerOverlayPrefs(container()));
  container.registerLazySingleton(
    () => TtTimerPipService(container()),
    dispose: (service) {
      service.dispose();
    },
  );
  container.registerLazySingleton(
    () => TtTimerLiveActivityService(container()),
    dispose: (service) => service.dispose(),
  );
  container.registerLazySingleton<TtTimerReminderPlatform>(
    FlutterTtTimerReminderPlatform.new,
  );
  container.registerLazySingleton(
    () => TtTimerReminderService(container(), container()),
    dispose: (service) => service.dispose(),
  );

  container.registerFactoryParam<TimesheetBloc, User?, void>(
    (viewer, _) => TimesheetBloc(
      loadEntries: container(),
      createEntry: container(),
      patchEntry: container(),
      deleteEntry: container(),
      persistTimerStop: container(),
      repository: container(),
      globalTimer: container(),
      viewer: viewer,
    ),
  );
}
