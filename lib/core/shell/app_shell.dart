import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/domain/entities/user.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/bloc/auth_state.dart';
import '../i18n/app_strings.dart';
import '../router/app_routes.dart';
import 'app_nav_config.dart';
import 'shell_header_inset.dart';
import 'shell_modal_scrim.dart';
import 'widgets/app_header_bar.dart';
import 'widgets/collapsible_header.dart';
import '../widgets/app_sheet.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child, this.modals});

  final Widget child;

  final ShellModalObserver? modals;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _exitDialogOpen = false;

  void _goBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  Future<void> _confirmExitApp(BuildContext context) async {
    if (_exitDialogOpen) return;
    _exitDialogOpen = true;
    final s = AppStrings.of(context);
    final confirmed = await showAppConfirmSheet(
      context: context,
      icon: Icons.logout_rounded,
      caption: 'Kosta Legal',
      title: s.exitAppTitle,
      message: s.exitAppText,
      confirmLabel: s.exitAppConfirm,
      cancelLabel: s.cancel,
    );
    _exitDialogOpen = false;
    if (confirmed) {
      await SystemNavigator.pop();
    }
  }

  Future<void> _onSystemBack(
    BuildContext context, {
    required bool isHome,
  }) async {
    if (isHome) {
      await _confirmExitApp(context);
      return;
    }
    _goBack(context);
  }

  Widget _scrim(Widget header) {
    final modals = widget.modals;
    return modals == null
        ? header
        : ShellModalScrim(observer: modals, child: header);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final user = state is AuthAuthenticated ? state.user : null;
        final loading = state is AuthLoading;
        final location = GoRouterState.of(context).uri.path;
        final isHome = location == AppRoutes.home || location == '/';
        final isFullScreen = AppRoutes.isFullScreen(location);
        final isTimeTrackingRoot = location == AppRoutes.timeTracking;
        final title = _titleForLocation(location, user, loading: loading);
        final headerHeight = AppHeaderBar.preferredHeight(context);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            _onSystemBack(context, isHome: isHome);
          },
          child: Scaffold(
            resizeToAvoidBottomInset: !isTimeTrackingRoot,
            body: Builder(
              builder: (context) {
                final media = MediaQuery.of(context);
                return ShellHeaderInset(
                  height: headerHeight,
                  statusBar: media.padding.top,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: MediaQuery(
                          data: isFullScreen
                              ? media
                              : media.copyWith(
                                  padding: media.padding.copyWith(
                                    top: headerHeight,
                                  ),
                                  viewPadding: media.viewPadding.copyWith(
                                    top: headerHeight,
                                  ),
                                ),
                          child: widget.child,
                        ),
                      ),
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: CollapsibleHeader(
                          visible: !isFullScreen,
                          builder: (context) => SizedBox(
                            height: headerHeight,
                            child: _scrim(
                              AppHeaderBar(
                                isHome: isHome,
                                title: title,
                                user: user,
                                loading: loading,
                                onBack: () => _goBack(context),
                                brandSection: isTimeTrackingRoot,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

String _titleForLocation(String location, User? user, {bool loading = false}) {
  if (location == AppRoutes.home || location == '/') {
    return 'Kosta Legal';
  }

  if (location == AppRoutes.timeTracking) return 'Время';
  if (location == AppRoutes.timeTrackingNewProject) return 'Новый проект';
  if (location.startsWith('${AppRoutes.timeTracking}/project/')) {
    return location.endsWith('/duplicates') ? 'Дубликаты записей' : 'Проект';
  }
  if (location == AppRoutes.timeTrackingNewInvoice) return 'Новый счёт';
  if (location == AppRoutes.timeTrackingCombinedInvoice) return 'Общий счёт';
  if (location.startsWith('${AppRoutes.timeTrackingInvoices}/')) return 'Счёт';
  if (location == AppRoutes.accountingInvoices) return 'Инвойсы';
  if (location == AppRoutes.accountingCard) return 'Корпоративная карта';
  if (location == AppRoutes.accountingReport ||
      location == AppRoutes.expensesReport) {
    return 'Отчётность';
  }

  for (final item in getVisibleAppNavItems(user, loading: loading)) {
    if (navItemMatchesLocation(item, location)) return item.label;
  }
  return 'Kosta Legal';
}
