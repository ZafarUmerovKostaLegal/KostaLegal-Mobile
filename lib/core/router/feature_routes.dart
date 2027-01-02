import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../features/file_manager/presentation/files_ui.dart';
import '../../features/file_manager/presentation/pages/file_manager_page.dart';
import '../../features/hr/presentation/bloc/hr_people_cubit.dart';
import '../../features/hr/presentation/hr_ui.dart';
import '../../features/hr/presentation/pages/hr_page.dart';
import '../../features/it_security/presentation/bloc/security_cubit.dart';
import '../../features/it_security/presentation/pages/it_security_page.dart';
import '../../features/it_security/presentation/security_ui.dart';
import '../../features/accounting/presentation/bloc/invoice_registry_cubit.dart';
import '../../features/accounting/presentation/pages/accounting_page.dart';
import '../../features/accounting/presentation/pages/invoice_registry_page.dart';
import '../../features/admin/domain/admin_logic.dart';
import '../../features/admin/presentation/bloc/admin_late_cubit.dart';
import '../../features/admin/presentation/bloc/admin_users_cubit.dart';
import '../../features/admin/presentation/bloc/user_card_cubit.dart';
import '../../features/admin/presentation/pages/admin_page.dart';
import '../../features/admin/presentation/pages/user_card_page.dart';
import '../../features/attendance/presentation/attendance_env.dart';
import '../../features/attendance/presentation/bloc/attendance_bloc.dart';
import '../../features/attendance/presentation/pages/attendance_page.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_event.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/correspondence/domain/corr_models.dart';
import '../../features/correspondence/presentation/bloc/corr_list_cubit.dart';
import '../../features/correspondence/presentation/pages/correspondence_page.dart';
import '../../features/legal_hub/presentation/bloc/hub_cubit.dart';
import '../../features/legal_hub/presentation/pages/legal_hub_page.dart';
import '../../features/notifications/domain/notifications_repository.dart';
import '../../features/outlook_pair/presentation/outlook_pair_cubit.dart';
import '../../features/outlook_pair/presentation/outlook_pair_page.dart';
import '../../features/expenses/domain/entities/expense_sections.dart';
import '../../features/expenses/domain/expense_report.dart';
import '../../features/expenses/presentation/bloc/corporate_card_cubit.dart';
import '../../features/expenses/presentation/bloc/expense_report_cubit.dart';
import '../../features/expenses/presentation/bloc/expenses_bloc.dart';
import '../../features/expenses/presentation/pages/corporate_card_page.dart';
import '../../features/expenses/presentation/pages/expense_detail_page.dart';
import '../../features/expenses/presentation/pages/expense_report_page.dart';
import '../../features/expenses/presentation/pages/expenses_page.dart';
import '../../features/auth/domain/entities/user.dart';
import '../../features/call_schedule/presentation/bloc/call_schedule_cubit.dart';
import '../../features/call_schedule/presentation/pages/call_schedule_page.dart';
import '../../features/contacts/presentation/bloc/contacts_cubit.dart';
import '../../features/contacts/presentation/bloc/internal_extensions_cubit.dart';
import '../../features/contacts/presentation/pages/contacts_page.dart';
import '../../features/contacts/presentation/pages/internal_communication_page.dart';
import '../../features/time_tracking/domain/tt_access.dart';
import '../auth/org_roles.dart';
import '../../features/info/presentation/pages/faq_page.dart';
import '../../features/inventory/presentation/bloc/inventory_cubit.dart';
import '../../features/inventory/presentation/bloc/inventory_tag_cubit.dart';
import '../../features/inventory/presentation/pages/inventory_page.dart';
import '../../features/inventory/presentation/pages/inventory_tag_page.dart';
import '../../features/kosta_daily/domain/repositories/chat_encryption_repository.dart';
import '../../features/kosta_daily/domain/repositories/chat_repository.dart';
import '../../features/kosta_daily/presentation/bloc/kosta_daily_bloc.dart';
import '../../features/kosta_daily/presentation/chat_notification_service.dart';
import '../../features/kosta_daily/presentation/chat_ui/core/router/app_router.dart';
import '../../features/kosta_daily/presentation/chat_ui/kosta_daily_scope.dart';
import '../../features/tickets/presentation/bloc/ticket_detail_bloc.dart';
import '../../features/tickets/presentation/bloc/tickets_list_bloc.dart';
import '../../features/tickets/presentation/pages/ticket_detail_page.dart';
import '../../features/tickets/presentation/pages/tickets_page.dart';
import '../../features/time_tracking/presentation/bloc/timesheet_bloc.dart';
import '../../features/time_tracking/presentation/pages/project_detail_page.dart';
import '../../features/time_tracking/presentation/pages/report_preview_page.dart';
import '../../features/time_tracking/presentation/pages/time_tracking_page.dart';
import '../../features/time_tracking/domain/entities/tt_duplicates.dart';
import '../../features/time_tracking/presentation/bloc/tt_invoice_create_cubit.dart';
import '../../features/time_tracking/presentation/pages/project_duplicates_page.dart';
import '../../features/time_tracking/presentation/pages/tt_combined_invoice_page.dart';
import '../../features/time_tracking/presentation/pages/tt_invoice_create_page.dart';
import '../../features/time_tracking/presentation/pages/tt_invoice_detail_page.dart';
import '../../features/time_tracking/presentation/pages/tt_project_form_page.dart';
import '../../features/time_tracking/time_tracking_composition.dart';
import '../../features/todo/data/todo_view_memory_impl.dart';
import '../../features/todo/presentation/bloc/todo_cubit.dart';
import '../../features/todo/presentation/pages/todo_page.dart';
import '../../features/vacation/domain/entities/vacation_models.dart';
import '../../features/vacation/presentation/bloc/vacation_cubit.dart';
import '../../features/vacation/presentation/pages/vacation_page.dart';
import '../../features/vacation/presentation/vacation_env.dart';
import 'app_routes.dart';
import 'route_access.dart';
import 'section_page.dart';

GoRoute timeTrackingRoute(GetIt container) => GoRoute(
  path: AppRoutes.timeTracking,
  pageBuilder: (context, state) {
    final auth = context.read<AuthBloc>().state;
    final viewer = auth is AuthAuthenticated ? auth.user : null;
    return sectionPage(
      state,
      RepositoryProvider.value(
        value: TimeTrackingRouteDependencies(
          reports: container(),
          overview: container(),
          tracking: container(),
          settings: container(),
          expenses: container(),
          invoices: container(),
          registry: container(),
          reportPrefs: container(),
          outlook: container(),
          timeRequest: container(),
          projects: container(),
          statistics: container(),
          firmBanks: container(),
        ),
        child: BlocProvider(
          create: (_) => container<TimesheetBloc>(param1: viewer),
          child: TimeTrackingPage(
            createOnOpen: AppRoutes.wantsCreate(state.uri),
            openReviews: state.uri.queryParameters['view'] == 'reviews',
          ),
        ),
      ),
      keyboardSpace: false,
    );
  },
  routes: [
    GoRoute(
      path: 'projects/new',
      pageBuilder: (context, state) => sectionPage(
        state,
        ProjectFormPage(
          env: container(),
          clientId: state.uri.queryParameters[AppRoutes.clientParam],
        ),
      ),
    ),
    GoRoute(
      path: 'reports/preview',
      pageBuilder: (context, state) => sectionPage(
        state,
        ReportPreviewPage(
          reports: container(),
          tracking: container(),
          settings: container(),
          request: switch (state.extra) {
            final ReportPreviewRequest request => request,
            _ => null,
          },
        ),
      ),
    ),
    GoRoute(
      path: 'invoices/new',
      pageBuilder: (context, state) => sectionPage(
        state,
        TtInvoiceCreatePage(
          invoices: container(),
          reports: container(),
          preset: switch (state.uri.queryParameters) {
            {'project': final project, 'from': final from, 'to': final to} =>
              TtInvoicePreset(projectId: project, from: from, to: to),
            _ => null,
          },
        ),
      ),
    ),
    GoRoute(
      path: 'invoices/combined',
      pageBuilder: (context, state) => sectionPage(
        state,
        TtCombinedInvoicePage(
          invoices: container(),
          reports: container(),
          templates: container(),
          printer: container(),
        ),
      ),
    ),
    GoRoute(
      path: 'invoices/:id',
      pageBuilder: (context, state) => sectionPage(
        state,
        TtInvoiceDetailPage(
          invoiceId: state.pathParameters['id'] ?? '',
          invoices: container(),
          printer: container(),
        ),
      ),
    ),
    GoRoute(
      path: 'project/:id/duplicates',
      pageBuilder: (context, state) {
        final query = state.uri.queryParameters;
        return sectionPage(
          state,
          ProjectDuplicatesPage(
            repository: container(),
            project: ProjectRef(
              query[AppRoutes.clientParam] ?? '',
              state.pathParameters['id'] ?? '',
            ),
            from: query['from'],
            to: query['to'],
          ),
        );
      },
    ),
    GoRoute(
      path: 'project/:id',
      pageBuilder: (context, state) {
        final auth = context.read<AuthBloc>().state;
        final viewer = auth is AuthAuthenticated ? auth.user : null;
        return sectionPage(
          state,
          ProjectDetailPage(
            projectId: state.pathParameters['id'] ?? '',
            clientId: state.uri.queryParameters[AppRoutes.clientParam],
            env: container(),
            canManage: canManageTimeTrackingSettings(viewer),
            canSeeInvoices: canManageInvoices(viewer),
          ),
        );
      },
    ),
  ],
);

GoRoute expensesRoute(GetIt container) {
  Widget withBloc(Widget child) =>
      BlocProvider(create: (_) => container<ExpensesBloc>(), child: child);

  return GoRoute(
    path: AppRoutes.expenses,
    pageBuilder: (context, state) => sectionPage(
      state,
      withBloc(
        ExpensesPage(
          createOnOpen: AppRoutes.wantsCreate(state.uri),
          status: state.uri.queryParameters['focus'] == 'pay'
              ? awaitingReimbursementStatus
              : null,
        ),
      ),
    ),
    routes: [
      for (final (path, section) in const [
        ('requests', ExpenseSection.approvals),
        ('corporate-card', ExpenseSection.corporateCard),
        ('partners', ExpenseSection.partners),
        ('clients', ExpenseSection.clients),
        ('cash', ExpenseSection.cash),
      ])
        GoRoute(
          path: path,
          pageBuilder: (context, state) =>
              sectionPage(state, withBloc(ExpensesPage(section: section))),
        ),
      GoRoute(
        path: 'report',
        pageBuilder: (context, state) => _expenseReportPage(state, container),
      ),
      GoRoute(
        path: ':id',
        pageBuilder: (context, state) {
          final page = ExpenseDetailPage(
            expenseId: state.pathParameters['id'] ?? '',
          );
          final existing = state.extra;
          final child = existing is ExpensesBloc && !existing.isClosed
              ? BlocProvider.value(value: existing, child: page)
              : withBloc(page);
          return sectionPage(state, child);
        },
      ),
    ],
  );
}

GoRoute ticketsRoute(GetIt container) => GoRoute(
  path: AppRoutes.tickets,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => container<TicketsListBloc>(),
      child: TicketsPage(createOnOpen: AppRoutes.wantsCreate(state.uri)),
    ),
  ),
);

GoRoute ticketDetailRoute(GetIt container) => GoRoute(
  path: AppRoutes.ticketDetail,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => container<TicketDetailBloc>(),
      child: TicketDetailPage(uuid: state.pathParameters['uuid'] ?? ''),
    ),
  ),
);

RouteBase chatRoute(GetIt container) => kostaDailyRoutes(
  shell: (context, state, child) => FullScreenSurface(
    child: KostaDailyScope(
      uri: state.uri,
      createBloc: () => container<KostaDailyBloc>(),
      repository: container<ChatRepository>(),
      notifications: container<ChatNotificationService>(),
      encryption: container<ChatEncryptionRepository>(),
      child: child,
    ),
  ),
);

GoRoute attendanceRoute(GetIt container) => GoRoute(
  path: AppRoutes.attendance,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => container<AttendanceBloc>(),
      child: AttendancePage(
        env: AttendanceEnv(cameras: container(), exporter: container()),
      ),
    ),
  ),
);

GoRoute vacationRoute(GetIt container) => GoRoute(
  path: AppRoutes.vacationSchedule,
  pageBuilder: (context, state) {
    final auth = context.read<AuthBloc>().state;
    final user = auth is AuthAuthenticated ? auth.user : null;
    return sectionPage(
      state,
      BlocProvider(
        create: (_) => VacationCubit(
          repository: container(),
          schedule: container(),
          attendance: container(),
          viewer: VacationViewer(
            id: user?.id ?? 0,
            email: user?.email ?? '',
            name: user?.displayName ?? '',
            role: user?.role,
            position: user?.position,
            permissions: user?.permissions ?? const {},
          ),
          tab: VacationTab.values.asNameMap()[state.uri.queryParameters['tab']],
        ),
        child: VacationPage(
          env: VacationEnv(
            repository: container(),
            schedule: container(),
            attendance: container(),
          ),
          createOnOpen: AppRoutes.wantsCreate(state.uri),
        ),
      ),
    );
  },
);

GoRoute todoRoute(GetIt container) => GoRoute(
  path: AppRoutes.todo,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (context) {
        final auth = context.read<AuthBloc>().state;
        return TodoCubit(
          repository: container(),
          memory: auth is AuthAuthenticated
              ? TodoViewMemoryImpl(container(), userId: auth.user.id)
              : null,
        );
      },
      child: TodoPage(
        openInvites: state.uri.queryParameters['invites'] == '1',
        onBack: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.home),
      ),
    ),
    fullScreen: true,
  ),
);

GoRoute inventoryRoute(GetIt container) => GoRoute(
  path: AppRoutes.inventory,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (context) => InventoryCubit(
        repository: container(),
        exporter: container(),
        role: _roleOf(context),
      ),
      child: InventoryPage(
        onOpenTag: (code) => context.push(AppRoutes.inventoryTag(code)),
      ),
    ),
  ),
  routes: [
    GoRoute(
      path: 'tag/:code',
      pageBuilder: (context, state) => sectionPage(
        state,
        BlocProvider(
          create: (context) => InventoryTagCubit(
            repository: container(),
            rawCode: state.pathParameters['code'] ?? '',
            role: _roleOf(context),
          )..load(),
          child: InventoryTagPage(
            onOpenInventory: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.inventory),
          ),
        ),
      ),
    ),
  ],
);

User? _userOf(BuildContext context) {
  final auth = context.read<AuthBloc>().state;
  return auth is AuthAuthenticated ? auth.user : null;
}

String? _roleOf(BuildContext context) => _userOf(context)?.role;

GoRoute callScheduleRoute(GetIt container) => GoRoute(
  path: AppRoutes.callSchedule,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => CallScheduleCubit(repository: container()),
      child: CallSchedulePage(repository: container(), user: _userOf(context)),
    ),
  ),
);

GoRoute correspondenceRoute(GetIt container) => GoRoute(
  path: AppRoutes.correspondence,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => CorrListCubit(
        repository: container(),
        user: _userOf(context),
        attention: state.uri.queryParameters['view'] == 'attention',
        direction:
            CorrDirection.values
                .asNameMap()[state.uri.queryParameters['direction']] ??
            CorrDirection.incoming,
        changes: container<NotificationsLive>().received.where(
          (item) => item.type.toLowerCase().startsWith('correspondence'),
        ),
      ),
      child: CorrespondencePage(repository: container()),
    ),
  ),
);

GoRoute legalHubRoute(GetIt container) => GoRoute(
  path: AppRoutes.legalHub,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => HubCubit(
        repository: container(),
        user: _userOf(context),
        changes: container<NotificationsLive>().topics.where(
          (topic) => topic == 'legal_hub',
        ),
      ),
      child: LegalHubPage(repository: container()),
    ),
  ),
);

GoRoute fileManagerRoute(GetIt container) => GoRoute(
  path: AppRoutes.fileManager,
  pageBuilder: (context, state) {
    final user = _userOf(context);
    return sectionPage(
      state,
      FileManagerPage(
        env: FilesEnv(
          disk: container(),
          matters: container(),
          contents: container(),
          uploads: container(),
          queue: container(),
          access: container(),
          admin: container(),
        ),
        userId: user?.id,
        canSeeDeleted: canAccessAdminPanel(user?.role, user?.position),
      ),
    );
  },
);

GoRoute hrRoute(GetIt container) => GoRoute(
  path: AppRoutes.hr,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) =>
          HrPeopleCubit(repository: container(), contacts: container())..load(),
      child: HrPage(
        env: HrEnv(repository: container(), inventory: container()),
        onOpenSchedule: () => context.push<void>(AppRoutes.vacationSchedule),
      ),
    ),
  ),
);

GoRoute itSecurityRoute(GetIt container) => GoRoute(
  path: AppRoutes.itSecurity,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) =>
          SecurityCubit(repository: container(), userStore: container())
            ..load(),
      child: ItSecurityPage(
        env: SecurityEnv(repository: container(), reports: container()),
      ),
    ),
  ),
);

GoRoute outlookPairRoute(GetIt container) => GoRoute(
  path: AppRoutes.outlookPair,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => OutlookPairCubit(container()),
      child: OutlookPairPage(
        onDone: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.home),
      ),
    ),
  ),
);

GoRoute faqRoute() => GoRoute(
  path: AppRoutes.faq,
  pageBuilder: (context, state) {
    final user = _userOf(context);
    final open =
        user != null &&
        routeAccessRedirect(user, AppRoutes.vacationSchedule) == null;
    return sectionPage(
      state,
      FaqPage(
        onOpenSchedule: open
            ? () => context.push(AppRoutes.vacationSchedule)
            : null,
      ),
    );
  },
);

GoRoute contactsRoute(GetIt container) => GoRoute(
  path: AppRoutes.contacts,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (context) {
        final user = _userOf(context);
        return ContactsCubit(
          repository: container(),
          access: ContactsAccess(
            userId: user?.id,
            canSeeClients: canAccessTimeTracking(
              email: user?.email,
              timeTrackingRole: user?.timeTrackingRole,
            ),
            canManageClients: canManageTimeTrackingSettings(user),
          ),
        );
      },
      child: const ContactsPage(),
    ),
  ),
);

GoRoute internalCommunicationRoute(GetIt container) => GoRoute(
  path: AppRoutes.internalCommunication,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (context) {
        final user = _userOf(context);
        return InternalExtensionsCubit(
          repository: container(),
          canManage: canManageInternalExtensions(user?.role, user?.position),
        );
      },
      child: const InternalCommunicationPage(),
    ),
  ),
);

GoRoute adminRoute(GetIt container) => GoRoute(
  path: AppRoutes.admin,
  pageBuilder: (context, state) => sectionPage(
    state,
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) {
            final auth = context.read<AuthBloc>();
            return AdminUsersCubit(
              repository: container(),
              access: AdminAccess(_userOf(context)),
              onOwnRoleChanged: () => auth.add(const AuthCheckRequested()),
            );
          },
        ),
        BlocProvider(
          create: (_) =>
              AdminLateCubit(attendance: container(), repository: container()),
        ),
      ],
      child: AdminPage(
        onOpenCard: (id) => context.push<void>(AppRoutes.userEditPath(id)),
      ),
    ),
  ),
  routes: [
    GoRoute(
      path: 'user/:id',
      pageBuilder: (context, state) => sectionPage(
        state,
        BlocProvider(
          create: (context) => UserCardCubit(
            repository: container(),
            access: AdminAccess(_userOf(context)),
            userId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
          ),
          child: UserCardPage(
            initialTab:
                UserCardTab.values
                    .asNameMap()[state.uri.queryParameters['tab']] ??
                UserCardTab.basic,
          ),
        ),
      ),
    ),
  ],
);

Page<void> _expenseReportPage(GoRouterState state, GetIt container) =>
    sectionPage(
      state,
      BlocProvider(
        create: (_) => ExpenseReportCubit(
          repository: container(),
          scope: state.uri.queryParameters['scope'] == 'partner'
              ? ExpenseReportScope.partner
              : ExpenseReportScope.company,
        ),
        child: const ExpenseReportPage(),
      ),
    );

GoRoute accountingRoute(GetIt container) => GoRoute(
  path: AppRoutes.accounting,
  pageBuilder: (context, state) =>
      sectionPage(state, AccountingPage(repository: container())),
  routes: [
    GoRoute(
      path: 'invoices',
      pageBuilder: (context, state) => sectionPage(
        state,
        BlocProvider(
          create: (_) => InvoiceRegistryCubit(repository: container()),
          child: const InvoiceRegistryPage(),
        ),
      ),
    ),
    GoRoute(
      path: 'card',
      pageBuilder: (context, state) => sectionPage(
        state,
        BlocProvider(
          create: (_) => CorporateCardCubit(repository: container()),
          child: const CorporateCardPage(),
        ),
      ),
    ),
    GoRoute(
      path: 'report',
      pageBuilder: (context, state) => _expenseReportPage(state, container),
    ),
  ],
);
