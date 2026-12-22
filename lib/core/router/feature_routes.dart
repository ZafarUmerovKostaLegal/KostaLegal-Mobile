import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../features/accounting/presentation/bloc/invoice_registry_cubit.dart';
import '../../features/accounting/presentation/pages/accounting_page.dart';
import '../../features/accounting/presentation/pages/invoice_registry_page.dart';
import '../../features/admin/domain/admin_logic.dart';
import '../../features/admin/presentation/bloc/admin_late_cubit.dart';
import '../../features/admin/presentation/bloc/admin_users_cubit.dart';
import '../../features/admin/presentation/bloc/user_card_cubit.dart';
import '../../features/admin/presentation/pages/admin_page.dart';
import '../../features/admin/presentation/pages/user_card_page.dart';
import '../../features/attendance/presentation/bloc/attendance_bloc.dart';
import '../../features/attendance/presentation/pages/attendance_page.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_event.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../../features/expenses/domain/entities/expense_sections.dart';
import '../../features/expenses/presentation/bloc/expenses_bloc.dart';
import '../../features/expenses/presentation/pages/expense_detail_page.dart';
import '../../features/expenses/presentation/pages/expenses_page.dart';
import '../../features/auth/domain/entities/user.dart';
import '../../features/contacts/presentation/bloc/contacts_cubit.dart';
import '../../features/contacts/presentation/bloc/internal_extensions_cubit.dart';
import '../../features/contacts/presentation/pages/contacts_page.dart';
import '../../features/contacts/presentation/pages/internal_communication_page.dart';
import '../../features/time_tracking/domain/tt_access.dart';
import '../auth/org_roles.dart';
import '../../features/inventory/presentation/bloc/inventory_cubit.dart';
import '../../features/inventory/presentation/bloc/inventory_tag_cubit.dart';
import '../../features/inventory/presentation/pages/inventory_page.dart';
import '../../features/inventory/presentation/pages/inventory_tag_page.dart';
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
import '../../features/time_tracking/presentation/pages/tt_invoice_create_page.dart';
import '../../features/time_tracking/presentation/pages/tt_invoice_detail_page.dart';
import '../../features/time_tracking/time_tracking_composition.dart';
import '../../features/todo/presentation/bloc/todo_cubit.dart';
import '../../features/todo/presentation/pages/todo_page.dart';
import '../../features/vacation/domain/entities/vacation_models.dart';
import '../../features/vacation/presentation/bloc/vacation_cubit.dart';
import '../../features/vacation/presentation/pages/vacation_page.dart';
import '../shell/stub_page.dart';
import 'app_routes.dart';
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
        ),
        child: BlocProvider(
          create: (_) => container<TimesheetBloc>(param1: viewer),
          child: TimeTrackingPage(
            createOnOpen: AppRoutes.wantsCreate(state.uri),
          ),
        ),
      ),
    );
  },
  routes: [
    GoRoute(
      path: 'projects/new',
      pageBuilder: (context, state) => sectionPage(
        state,
        const StubPage(
          title: 'Новый проект',
          routeId: AppRoutes.timeTrackingNewProject,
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
        TtInvoiceCreatePage(invoices: container(), reports: container()),
      ),
    ),
    GoRoute(
      path: 'invoices/:id',
      pageBuilder: (context, state) => sectionPage(
        state,
        TtInvoiceDetailPage(
          invoiceId: state.pathParameters['id'] ?? '',
          invoices: container(),
        ),
      ),
    ),
    GoRoute(
      path: 'project/:id',
      pageBuilder: (context, state) => sectionPage(
        state,
        ProjectDetailPage(
          projectId: state.pathParameters['id'] ?? '',
          repository: container(),
        ),
      ),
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
      withBloc(ExpensesPage(createOnOpen: AppRoutes.wantsCreate(state.uri))),
    ),
    routes: [
      for (final (path, section) in const [
        ('requests', ExpenseSection.approvals),
        ('corporate-card', ExpenseSection.corporateCard),
        ('partners', ExpenseSection.partners),
        ('clients', ExpenseSection.clients),
        ('cash', ExpenseSection.cash),
        ('report', ExpenseSection.company),
      ])
        GoRoute(
          path: path,
          pageBuilder: (context, state) =>
              sectionPage(state, withBloc(ExpensesPage(section: section))),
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
      child: const AttendancePage(),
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
          viewer: VacationViewer(
            id: user?.id ?? 0,
            email: user?.email ?? '',
            name: user?.displayName ?? '',
            role: user?.role,
            position: user?.position,
            permissions: user?.permissions ?? const {},
          ),
        ),
        child: VacationPage(createOnOpen: AppRoutes.wantsCreate(state.uri)),
      ),
    );
  },
);

GoRoute todoRoute(GetIt container) => GoRoute(
  path: AppRoutes.todo,
  pageBuilder: (context, state) => sectionPage(
    state,
    BlocProvider(
      create: (_) => TodoCubit(repository: container()),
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
      create: (context) => InternalExtensionsCubit(
        repository: container(),
        canManage: hasFullTicketAccessRole(_roleOf(context)),
      ),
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
        const StubPage(
          title: 'Корпоративная карта',
          routeId: AppRoutes.accountingCard,
        ),
      ),
    ),
    GoRoute(
      path: 'report',
      pageBuilder: (context, state) => sectionPage(
        state,
        const StubPage(
          title: 'Отчётность',
          routeId: AppRoutes.accountingReport,
        ),
      ),
    ),
  ],
);
