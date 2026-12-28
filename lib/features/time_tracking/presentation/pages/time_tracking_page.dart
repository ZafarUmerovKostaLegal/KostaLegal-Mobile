import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/tt_access.dart';
import '../../time_tracking_composition.dart';
import '../outlook_time_request.dart';
import '../pages/timesheet_page.dart';
import '../panels/tt_clients_panel.dart';
import '../panels/tt_expenses_tab.dart';
import '../panels/tt_invoices_panel.dart';
import '../panels/tt_projects_panel.dart';
import '../panels/tt_reports_panel.dart';
import '../panels/tt_statistics_panel.dart';
import '../panels/tt_users_panel.dart';
import '../settings/time_tracking_settings_panel.dart';
import '../widgets/time_tracking_sections_sheet.dart';

const _kPrimaryTabs = [
  TimeTrackingTab.timesheet,
  TimeTrackingTab.expenses,
  TimeTrackingTab.reports,
  TimeTrackingTab.invoices,
];

const _kMoreTabs = [
  TimeTrackingTab.statistics,
  TimeTrackingTab.clients,
  TimeTrackingTab.projects,
  TimeTrackingTab.users,
  TimeTrackingTab.settings,
];

class TimeTrackingPage extends StatefulWidget {
  const TimeTrackingPage({
    super.key,
    this.createOnOpen = false,
    this.openReviews = false,
  });

  final bool createOnOpen;
  final bool openReviews;

  @override
  State<TimeTrackingPage> createState() => _TimeTrackingPageState();
}

class _TimeTrackingPageState extends State<TimeTrackingPage> {
  late TimeTrackingTab _tab = widget.openReviews
      ? TimeTrackingTab.reports
      : TimeTrackingTab.timesheet;
  late bool _openReviews = widget.openReviews;
  late bool _createOnOpen = widget.createOnOpen;
  int _pendingReports = 0;
  bool _pendingLoaded = false;
  OutlookTimeRequest? _timeRequest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final request = TimeTrackingRouteDependencies.of(context).timeRequest;
    if (request == _timeRequest) return;
    _timeRequest?.removeListener(_onTimeRequest);
    _timeRequest = request?..addListener(_onTimeRequest);
  }

  @override
  void dispose() {
    _timeRequest?.removeListener(_onTimeRequest);
    super.dispose();
  }

  void _onTimeRequest() {
    if (_tab == TimeTrackingTab.timesheet) return;
    _createOnOpen = false;
    setState(() => _tab = TimeTrackingTab.timesheet);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (_, state) {
        final tabs = getVisibleTimeTrackingTabs(
          state is AuthAuthenticated ? state.user : null,
        );
        if (tabs.isNotEmpty && !tabs.contains(_tab)) {
          setState(() => _tab = tabs.first);
        }
        _ensurePendingBadge(tabs);
      },
      builder: (context, authState) {
        final user = authState is AuthAuthenticated ? authState.user : null;
        final tabs = getVisibleTimeTrackingTabs(user);
        if (tabs.isEmpty) {
          return const Center(child: Text('Нет доступа к учёту времени'));
        }
        final activeTab = tabs.contains(_tab) ? _tab : tabs.first;
        final canManage = canManageTimeTrackingSettings(user);
        final primary = _kPrimaryTabs.where(tabs.contains).toList();
        final more = _kMoreTabs.where(tabs.contains).toList();
        final showMore = more.isNotEmpty;
        final destinations = <_NavItem>[
          for (final tab in primary)
            _NavItem(
              tab: tab,
              label: timeTrackingTabLabel(tab),
              icon: _iconFor(tab),
              badgeCount: tab == TimeTrackingTab.reports ? _pendingReports : 0,
            ),
          if (showMore)
            const _NavItem(
              tab: null,
              label: 'Ещё',
              icon: Icons.more_horiz_rounded,
            ),
        ];
        final selectedIndex = _selectedIndex(
          destinations: destinations,
          activeTab: activeTab,
          moreTabs: more,
        );

        _ensurePendingBadge(tabs);

        void onSelect(int index) {
          _createOnOpen = false;
          _openReviews = false;
          final item = destinations[index];
          if (item.tab == null) {
            _openMoreSheet(context, more, activeTab);
            return;
          }
          setState(() => _tab = item.tab!);
        }

        return AppTabScaffold(
          selectedIndex: selectedIndex,
          onSelected: onSelect,
          items: [
            for (final item in destinations)
              FloatingNavItem(
                label: item.label,
                icon: item.icon,
                selectedIcon: _selectedIconFor(item),
                badgeCount: item.badgeCount,
              ),
          ],
          body: _buildTab(
            activeTab,
            canManage: canManage,
            canOpenReports: tabs.contains(TimeTrackingTab.reports),
            user: user,
          ),
        );
      },
    );
  }

  int _selectedIndex({
    required List<_NavItem> destinations,
    required TimeTrackingTab activeTab,
    required List<TimeTrackingTab> moreTabs,
  }) {
    if (moreTabs.contains(activeTab)) {
      final moreIndex = destinations.indexWhere((d) => d.tab == null);
      return moreIndex >= 0 ? moreIndex : 0;
    }
    final index = destinations.indexWhere((d) => d.tab == activeTab);
    return index >= 0 ? index : 0;
  }

  void _ensurePendingBadge(List<TimeTrackingTab> tabs) {
    if (_pendingLoaded || !tabs.contains(TimeTrackingTab.reports)) return;
    _pendingLoaded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        final count = (await TimeTrackingRouteDependencies.of(
          context,
        ).reports.listPending()).length;
        if (!mounted) return;
        setState(() => _pendingReports = count);
      } catch (_) {}
    });
  }

  Widget _buildTab(
    TimeTrackingTab tab, {
    required bool canManage,
    required bool canOpenReports,
    required User? user,
  }) {
    switch (tab) {
      case TimeTrackingTab.timesheet:
        return TimesheetPage(
          embedded: true,
          createOnOpen: _createOnOpen,
          outlook: TimeTrackingRouteDependencies.of(context).outlook,
          timeRequest: _timeRequest,
        );
      case TimeTrackingTab.expenses:
        return const TtExpensesTab();
      case TimeTrackingTab.reports:
        return TtReportsPanel(
          initialPendingCount: _pendingReports,
          openReviews: _openReviews,
          onPendingCountChanged: (count) {
            if (mounted && _pendingReports != count) {
              setState(() => _pendingReports = count);
            }
          },
        );
      case TimeTrackingTab.statistics:
        final deps = TimeTrackingRouteDependencies.of(context);
        return TtStatisticsPanel(
          repository: deps.statistics!,
          tracking: deps.tracking,
          userId: user?.id ?? 0,
        );
      case TimeTrackingTab.invoices:
        return TtInvoicesPanel(
          onOpenReports: canOpenReports
              ? () => setState(() => _tab = TimeTrackingTab.reports)
              : null,
        );
      case TimeTrackingTab.clients:
        return TtClientsPanel(canManage: canManage);
      case TimeTrackingTab.projects:
        return TtProjectsPanel(canManage: canManage);
      case TimeTrackingTab.users:
        return TtUsersPanel(viewer: user);
      case TimeTrackingTab.settings:
        return TimeTrackingSettingsPanel(canManage: canManage);
    }
  }

  Future<void> _openMoreSheet(
    BuildContext context,
    List<TimeTrackingTab> moreTabs,
    TimeTrackingTab activeTab,
  ) async {
    if (moreTabs.isEmpty) return;
    final selected = await showAppSheet<TimeTrackingTab>(
      context: context,
      builder: (_) => TimeTrackingSectionsSheet(
        tabs: moreTabs,
        selected: moreTabs.contains(activeTab) ? activeTab : null,
        title: 'Ещё',
      ),
    );
    if (!mounted || selected == null) return;
    final auth = this.context.read<AuthBloc>().state;
    final allowedTabs = getVisibleTimeTrackingTabs(
      auth is AuthAuthenticated ? auth.user : null,
    );
    if (allowedTabs.contains(selected)) setState(() => _tab = selected);
  }

  IconData _selectedIconFor(_NavItem item) => switch (item.tab) {
    TimeTrackingTab.timesheet => Icons.watch_later_rounded,
    TimeTrackingTab.expenses => Icons.credit_card_rounded,
    TimeTrackingTab.reports => Icons.description_rounded,
    TimeTrackingTab.invoices => Icons.receipt_long_rounded,
    _ => item.icon,
  };

  IconData _iconFor(TimeTrackingTab tab) => switch (tab) {
    TimeTrackingTab.timesheet => Icons.schedule_outlined,
    TimeTrackingTab.expenses => Icons.credit_card_outlined,
    TimeTrackingTab.reports => Icons.description_outlined,
    TimeTrackingTab.statistics => Icons.insights_outlined,
    TimeTrackingTab.invoices => Icons.receipt_long_outlined,
    TimeTrackingTab.clients => Icons.business_outlined,
    TimeTrackingTab.projects => Icons.folder_outlined,
    TimeTrackingTab.users => Icons.groups_outlined,
    TimeTrackingTab.settings => Icons.settings_outlined,
  };
}

class _NavItem {
  const _NavItem({
    required this.tab,
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });

  final TimeTrackingTab? tab;
  final String label;
  final IconData icon;
  final int badgeCount;
}
