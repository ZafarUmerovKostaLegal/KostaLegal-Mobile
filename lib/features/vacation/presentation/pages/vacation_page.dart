import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_tab_scaffold.dart';
import '../../../../core/widgets/create_on_open.dart';
import '../../../../core/widgets/floating_nav_bar.dart';
import '../bloc/vacation_cubit.dart';
import '../vacation_env.dart';
import '../vacation_ui.dart';
import '../widgets/leave_request_form.dart';
import '../widgets/vacation_calendar_tab.dart';
import '../widgets/vacation_home_tab.dart';
import '../widgets/vacation_requests_tab.dart';

class VacationPage extends StatefulWidget {
  const VacationPage({super.key, required this.env, this.createOnOpen = false});

  final VacationEnv env;

  final bool createOnOpen;

  @override
  State<VacationPage> createState() => _VacationPageState();
}

class _VacationPageState extends State<VacationPage> with CreateOnOpen {
  @override
  bool get createOnOpen => widget.createOnOpen;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<VacationCubit>();
    if (cubit.state.load == VacationLoad.initial) cubit.start();
  }

  Future<void> _refresh() => context.read<VacationCubit>().refresh();

  @override
  Widget build(BuildContext context) =>
      RepositoryProvider.value(value: widget.env, child: _page(context));

  Widget _page(BuildContext context) {
    return BlocConsumer<VacationCubit, VacationState>(
      listenWhen: (a, b) => a.messageId != b.messageId && b.message != null,
      listener: (context, state) => context.showAppMessage(state.message!),
      builder: (context, state) {
        final cubit = context.read<VacationCubit>();
        final tabs = state.tabs;
        final tab = tabs.contains(state.tab) ? state.tab : VacationTab.home;
        final ready = state.load == VacationLoad.ready;
        final loading = state.refreshing || state.load == VacationLoad.loading;
        if (ready) openCreateOnce(() => showLeaveRequestForm(this.context));

        return _TopProgressOverlay(
          visible: loading,
          child: AppTabScaffold(
            selectedIndex: tabs.indexOf(tab),
            onSelected: (index) => cubit.selectTab(tabs[index]),
            items: [
              for (final t in tabs)
                _navItem(t, switch (t) {
                  VacationTab.inbox => state.inboxBadge,
                  VacationTab.requests => state.minePending,
                  _ => 0,
                }),
            ],
            body: ResponsivePageBody(
              edgeToEdge: true,
              child: _body(state, tab),
            ),
          ),
        );
      },
    );
  }

  static FloatingNavItem _navItem(VacationTab tab, int badge) {
    final (label, icon, selectedIcon) = switch (tab) {
      VacationTab.home => (
        'Отпуск',
        Icons.beach_access_outlined,
        Icons.beach_access_rounded,
      ),
      VacationTab.calendar => (
        'Календарь',
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded,
      ),
      VacationTab.inbox => (
        'Входящие',
        Icons.how_to_reg_outlined,
        Icons.how_to_reg_rounded,
      ),
      VacationTab.requests => (
        'Заявки',
        Icons.description_outlined,
        Icons.description_rounded,
      ),
    };
    return FloatingNavItem(
      label: label,
      icon: icon,
      selectedIcon: selectedIcon,
      badgeCount: badge,
    );
  }

  Widget _body(VacationState state, VacationTab tab) {
    if (state.load == VacationLoad.failure) {
      return ListView(
        children: [
          VacationMessage(
            icon: Icons.cloud_off_rounded,
            title: 'Не удалось загрузить график отпусков',
            text: state.error,
            action: FilledButton(
              style: appButtonStyle,
              onPressed: () => context.read<VacationCubit>().start(),
              child: const Text('Повторить'),
            ),
          ),
        ],
      );
    }
    if (state.load != VacationLoad.ready) return const _Skeleton();
    return switch (tab) {
      VacationTab.home => VacationHomeTab(onRefresh: _refresh),
      VacationTab.calendar => VacationCalendarTab(onRefresh: _refresh),
      VacationTab.inbox => VacationRequestsTab(
        key: const ValueKey('inbox'),
        inbox: true,
        onRefresh: _refresh,
      ),
      VacationTab.requests => VacationRequestsTab(
        key: const ValueKey('mine'),
        inbox: false,
        onRefresh: _refresh,
      ),
    };
  }
}

class _TopProgressOverlay extends StatefulWidget {
  const _TopProgressOverlay({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  State<_TopProgressOverlay> createState() => _TopProgressOverlayState();
}

class _TopProgressOverlayState extends State<_TopProgressOverlay> {
  final _controller = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) {
    final active =
        widget.visible && (ModalRoute.of(context)?.isCurrent ?? true);
    return OverlayPortal(
      controller: _controller,
      overlayLocation: OverlayChildLocation.rootOverlay,
      overlayChildBuilder: (_) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: active
            ? const IgnorePointer(
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                ),
              )
            : const SizedBox.shrink(),
      ),
      child: widget.child,
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.surfaceContainerHigh;
    Widget box(double h) => Container(
      height: h,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(14),
      ),
    );
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: PageInsets.horizontal(context),
      children: [box(210), box(76), box(64), box(88), box(88)],
    );
  }
}
