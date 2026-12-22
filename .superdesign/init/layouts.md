# Layouts

## app_shell
- File: `lib/core/shell/app_shell.dart`

```dart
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
import 'widgets/app_header_bar.dart';

/// App chrome without drawer/rail — navigation is via home hub tiles.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.exitAppTitle),
        content: Text(s.exitAppText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.exitAppConfirm),
          ),
        ],
      ),
    );
    _exitDialogOpen = false;
    if (confirmed == true) {
      await SystemNavigator.pop();
    }
  }

  Future<void> _onSystemBack(BuildContext context, {required bool isHome}) async {
    if (isHome) {
      await _confirmExitApp(context);
      return;
    }
    _goBack(context);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final user = state is AuthAuthenticated ? state.user : null;
        final loading = state is AuthLoading;
        final location = GoRouterState.of(context).uri.path;
        final isHome = location == AppRoutes.home || location == '/';
        final isKostaDaily = location == AppRoutes.kostaDaily ||
            location.startsWith('${AppRoutes.kostaDaily}/');
        final isTimeTracking = location == AppRoutes.timeTracking ||
            location.startsWith('${AppRoutes.timeTracking}/');
        final hideChromeHeader = isKostaDaily || isTimeTracking;
        final title = _titleForLocation(location, user, loading: loading);

        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            _onSystemBack(context, isHome: isHome);
          },
          child: Scaffold(
            appBar: hideChromeHeader
                ? null
                : PreferredSize(
                    preferredSize: Size.fromHeight(
                      AppHeaderBar.preferredHeight(context),
                    ),
                    child: AppHeaderBar(
                      isHome: isHome,
                      title: title,
                      user: user,
                      loading: loading,
                      onBack: () => _goBack(context),
                    ),
                  ),
            // Header already includes status-bar inset; keep bottom/side
            // device paddings so lists/controls clear home indicator & notches.
            body: hideChromeHeader
                ? widget.child
                : SafeArea(
                    top: false,
                    child: widget.child,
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
  if (location == AppRoutes.kostaLegalAi ||
      location.startsWith('${AppRoutes.kostaLegalAi}/')) {
    return 'Kosta Legal AI';
  }

  for (final item in getVisibleAppNavItems(user, loading: loading)) {
    if (navItemMatchesLocation(item, location)) return item.label;
  }
  return 'Kosta Legal';
}

```

## app_header_bar
- File: `lib/core/shell/widgets/app_header_bar.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../features/auth/domain/entities/user.dart';
import '../../i18n/app_strings.dart';
import '../../router/app_routes.dart';
import '../../theme/system_ui.dart';
import 'header_action_button.dart';
import 'header_toolbar.dart';

/// Custom top bar (React page header style).
class AppHeaderBar extends StatelessWidget {
  const AppHeaderBar({
    super.key,
    required this.isHome,
    required this.title,
    required this.user,
    required this.loading,
    required this.onBack,
  });

  final bool isHome;
  final String title;
  final User? user;
  final bool loading;
  final VoidCallback onBack;

  static const double barHeight = 60;
  static const double _dividerHeight = 1;

  static double preferredHeight(BuildContext context) =>
      barHeight + _dividerHeight + MediaQuery.paddingOf(context).top;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = AppStrings.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final brightness = Theme.of(context).brightness;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.overlayFor(brightness),
      child: Material(
        color: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: topInset),
            SizedBox(
              height: barHeight,
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: isHome
                          ? const HeaderBrand()
                          : _SectionLeading(
                              title: title,
                              onBack: onBack,
                              homeAria: s.homeAria,
                            ),
                    ),
                    HeaderToolbarActions(user: user, loading: loading),
                  ],
                ),
              ),
            ),
            Divider(
              height: _dividerHeight,
              thickness: _dividerHeight,
              color: scheme.outlineVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLeading extends StatelessWidget {
  const _SectionLeading({
    required this.title,
    required this.onBack,
    required this.homeAria,
  });

  final String title;
  final VoidCallback onBack;
  final String homeAria;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        HeaderActionButton(
          icon: Icons.arrow_back_rounded,
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: onBack,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  height: 1.15,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              GestureDetector(
                onTap: () => context.go(AppRoutes.home),
                child: Text(
                  homeAria,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

```

## header_toolbar
- File: `lib/core/shell/widgets/header_toolbar.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../features/auth/domain/entities/user.dart';
import '../../constants/assets.dart';
import '../../i18n/app_strings.dart';
import '../../router/app_routes.dart';
import '../../theme/theme_controller.dart';
import 'header_action_button.dart';
import 'header_user_menu.dart';

/// Compact logo mark (taps to home) with a tight press target.
class HeaderBrand extends StatefulWidget {
  const HeaderBrand({super.key});

  @override
  State<HeaderBrand> createState() => _HeaderBrandState();
}

class _HeaderBrandState extends State<HeaderBrand> {
  bool _pressed = false;

  void _goHome() {
    final loc = GoRouterState.of(context).uri.path;
    if (loc != AppRoutes.home) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(
        message: s.homeAria,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: _goHome,
            behavior: HitTestBehavior.opaque,
            child: AnimatedOpacity(
              opacity: _pressed ? 0.65 : 1,
              duration: const Duration(milliseconds: 100),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                child: SvgPicture.asset(
                  AppAssets.logo,
                  height: 26,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Theme / notifications / user menu cluster.
class HeaderToolbarActions extends StatelessWidget {
  const HeaderToolbarActions({
    super.key,
    required this.user,
    required this.loading,
  });

  final User? user;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final themeController = context.read<ThemeController>();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListenableBuilder(
          listenable: themeController,
          builder: (context, _) {
            final dark = themeController.isDark;
            return HeaderActionButton(
              icon: dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              tooltip: dark ? s.themeLight : s.themeDark,
              onPressed: themeController.toggle,
            );
          },
        ),
        const SizedBox(width: 2),
        HeaderActionButton(
          icon: Icons.notifications_none_rounded,
          tooltip: s.notifications,
          onPressed: () {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(s.notificationsSoon)));
          },
        ),
        const SizedBox(width: 4),
        HeaderUserMenu(user: user, loading: loading),
        const SizedBox(width: 8),
      ],
    );
  }
}

```

## header_action_button
- File: `lib/core/shell/widgets/header_action_button.dart`

```dart
import 'package:flutter/material.dart';

/// Compact ghost icon button for the business-style app header.
class HeaderActionButton extends StatefulWidget {
  const HeaderActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool active;

  @override
  State<HeaderActionButton> createState() => _HeaderActionButtonState();
}

class _HeaderActionButtonState extends State<HeaderActionButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.primary;
    final muted = scheme.onSurfaceVariant;
    final highlighted = widget.active || _hovered || _pressed;

    final fill = widget.active
        ? Color.lerp(accent, scheme.surface, 0.9)!
        : highlighted
            ? scheme.onSurface.withValues(alpha: 0.05)
            : Colors.transparent;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.active
                    ? Color.lerp(accent, scheme.outlineVariant, 0.55)!
                    : highlighted
                        ? scheme.outlineVariant.withValues(alpha: 0.7)
                        : Colors.transparent,
              ),
            ),
            child: Icon(
              widget.icon,
              size: 22,
              color: widget.active ? accent : muted,
            ),
          ),
        ),
      ),
    );
  }
}

```

## header_user_menu
- File: `lib/core/shell/widgets/header_user_menu.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../features/auth/domain/entities/user.dart';
import '../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../../features/auth/presentation/bloc/auth_event.dart';
import '../../i18n/app_strings.dart';
import '../../locale/app_locale_controller.dart';

String headerInitials(User user) {
  final name = user.displayName.trim();
  if (name.isNotEmpty) {
    final parts = name
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first.length >= 2
        ? parts.first.substring(0, 2).toUpperCase()
        : parts.first.toUpperCase();
  }
  final email = user.email.trim();
  if (email.length >= 2) return email.substring(0, 2).toUpperCase();
  return '?';
}

String shortDisplayName(User? user, String fallback) {
  final name = user?.displayName.trim() ?? '';
  if (name.isEmpty) {
    final email = user?.email.trim() ?? '';
    if (email.isNotEmpty) return email.split('@').first;
    return fallback;
  }
  final parts = name.split(RegExp(r'\s+'));
  if (parts.length == 1) return parts.first;
  return '${parts.first} ${parts.last[0]}.';
}

/// Profile trigger + custom overlay menu (language + logout).
class HeaderUserMenu extends StatefulWidget {
  const HeaderUserMenu({super.key, required this.user, this.loading = false});

  final User? user;
  final bool loading;

  @override
  State<HeaderUserMenu> createState() => _HeaderUserMenuState();
}

class _HeaderUserMenuState extends State<HeaderUserMenu>
    with SingleTickerProviderStateMixin {
  static const _openDuration = Duration(milliseconds: 220);
  static const _closeDuration = Duration(milliseconds: 160);

  final _link = LayerLink();
  final _overlayController = OverlayPortalController();
  late final AnimationController _menuController;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<Offset> _slide;
  bool _hovered = false;
  bool _closing = false;

  bool get _open => _overlayController.isShowing;

  @override
  void initState() {
    super.initState();
    _menuController = AnimationController(
      vsync: this,
      duration: _openDuration,
      reverseDuration: _closeDuration,
    );
    final curved = CurvedAnimation(
      parent: _menuController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _fade = curved;
    _scale = Tween<double>(begin: 0.94, end: 1).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.04),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void dispose() {
    _menuController.dispose();
    super.dispose();
  }

  Future<void> _openMenu() async {
    if (_open || _closing) return;
    _overlayController.show();
    setState(() {});
    await _menuController.forward(from: 0);
  }

  Future<void> _closeMenu() async {
    if (!_open || _closing) return;
    _closing = true;
    setState(() {});
    try {
      await _menuController.reverse();
    } finally {
      if (mounted) {
        _overlayController.hide();
        _closing = false;
        setState(() {});
      }
    }
  }

  Future<void> _toggle() async {
    if (_open) {
      await _closeMenu();
    } else {
      await _openMenu();
    }
  }

  Future<void> _confirmLogout() async {
    await _closeMenu();
    if (!mounted) return;
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.logoutTitle),
        content: Text(s.logoutText),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.logoutConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      context.read<AuthBloc>().add(const AuthLogoutRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final name = widget.loading
        ? s.loading
        : shortDisplayName(widget.user, s.userFallback);
    final role = widget.loading ? s.loading : (widget.user?.role ?? '—');
    final initials = widget.user != null && !widget.loading
        ? headerInitials(widget.user!)
        : null;
    final fullName = widget.loading
        ? s.loading
        : (widget.user?.displayName.trim().isNotEmpty == true
              ? widget.user!.displayName.trim()
              : name);
    final email = widget.user?.email.trim() ?? '';
    final showText = MediaQuery.sizeOf(context).width >= 520;
    final highlighted = _open || _hovered;

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _overlayController,
        overlayChildBuilder: (context) {
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _closeMenu,
                  child: const SizedBox.expand(),
                ),
              ),
              CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.bottomRight,
                followerAnchor: Alignment.topRight,
                offset: const Offset(0, 8),
                child: FadeTransition(
                  opacity: _fade,
                  child: SlideTransition(
                    position: _slide,
                    child: ScaleTransition(
                      scale: _scale,
                      alignment: Alignment.topRight,
                      child: _UserMenuPanel(
                        fullName: fullName,
                        email: email.isNotEmpty ? email : role,
                        role: role,
                        initials: initials,
                        onLogout: _confirmLogout,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: Tooltip(
          message: s.userMenu,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              onTap: _toggle,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                constraints: const BoxConstraints(maxWidth: 200, minHeight: 40),
                padding: EdgeInsets.fromLTRB(showText ? 6 : 4, 4, 6, 4),
                decoration: BoxDecoration(
                  color: highlighted
                      ? scheme.onSurface.withValues(alpha: 0.04)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: highlighted
                        ? scheme.outlineVariant.withValues(alpha: 0.85)
                        : scheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Avatar(initials: initials, size: 28),
                    if (showText) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                height: 1.15,
                                letterSpacing: -0.1,
                                color: scheme.onSurface,
                              ),
                            ),
                            Text(
                              role,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w400,
                                height: 1.2,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(width: 2),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UserMenuPanel extends StatelessWidget {
  const _UserMenuPanel({
    required this.fullName,
    required this.email,
    required this.role,
    required this.initials,
    required this.onLogout,
  });

  final String fullName;
  final String email;
  final String role;
  final String? initials;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = AppStrings.of(context);
    final localeController = context.read<AppLocaleController>();
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 248, maxWidth: 280),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: isDark ? 0.8 : 1),
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _Avatar(initials: initials, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.15,
                              height: 1.25,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              height: 1.3,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (email != role) ...[
                            const SizedBox(height: 2),
                            Text(
                              role,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                height: 1.25,
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 12),
                Text(
                  s.language.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.7,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 8),
                ListenableBuilder(
                  listenable: localeController,
                  builder: (context, _) {
                    final code = localeController.locale.languageCode;
                    return Row(
                      children: [
                        Expanded(
                          child: _LangButton(
                            label: s.languageRu,
                            selected: code == 'ru',
                            onTap: () => localeController.setLocale(
                              const Locale('ru'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _LangButton(
                            label: s.languageEn,
                            selected: code == 'en',
                            onTap: () => localeController.setLocale(
                              const Locale('en'),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 6),
                _LogoutRow(label: s.logout, onTap: onLogout),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoutRow extends StatefulWidget {
  const _LogoutRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_LogoutRow> createState() => _LogoutRowState();
}

class _LogoutRowState extends State<_LogoutRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final danger = scheme.error;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: _hovered
                ? danger.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 18, color: danger),
              const SizedBox(width: 10),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: danger,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials, this.size = 28});

  final String? initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color.lerp(scheme.primary, scheme.surface, 0.88),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: initials != null
          ? Text(
              initials!,
              style: TextStyle(
                fontSize: size * 0.38,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            )
          : Icon(
              Icons.person_outline,
              size: size * 0.55,
              color: scheme.onSurfaceVariant,
            ),
    );
  }
}

class _LangButton extends StatelessWidget {
  const _LangButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? Color.lerp(scheme.primary, scheme.surface, 0.9)
          : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: selected
              ? Color.lerp(scheme.primary, scheme.outlineVariant, 0.55)!
              : scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? scheme.primary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

```


