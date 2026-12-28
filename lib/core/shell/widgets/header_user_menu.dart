import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../widgets/app_icon.dart';
import '../../../features/auth/domain/entities/user.dart';
import '../../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../../features/auth/presentation/bloc/auth_event.dart';
import '../../../features/festive/presentation/festive_controller.dart';
import '../../auth/account_access.dart';
import '../../i18n/app_strings.dart';
import '../../router/app_routes.dart';
import '../../platform/app_platform.dart';
import '../../widgets/liquid_glass.dart';
import '../../locale/app_locale_controller.dart';
import '../../widgets/app_sheet.dart';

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

  Future<void> _openOutlookPair() async {
    await _closeMenu();
    if (!mounted) return;
    final router = GoRouter.of(context);
    if (router.state.matchedLocation != AppRoutes.outlookPair) {
      router.push(AppRoutes.outlookPair);
    }
  }

  Future<void> _confirmLogout() async {
    await _closeMenu();
    if (!mounted) return;
    final s = AppStrings.of(context);
    final confirmed = await showAppConfirmSheet(
      context: context,
      icon: Icons.logout_rounded,
      caption: 'Аккаунт',
      title: s.logoutTitle,
      message: s.logoutText,
      confirmLabel: s.logoutConfirm,
      cancelLabel: s.cancel,
      danger: true,
    );
    if (confirmed && mounted) {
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
                  opacity: AppPlatform.isCupertino
                      ? kAlwaysCompleteAnimation
                      : _fade,
                  child: SlideTransition(
                    position: _slide,
                    child: ScaleTransition(
                      scale: AppPlatform.isCupertino ? _fade : _scale,
                      alignment: Alignment.topRight,
                      child: _UserMenuPanel(
                        fullName: fullName,
                        email: email.isNotEmpty ? email : role,
                        role: role,
                        initials: initials,
                        onOutlook: isRestrictedAccount(email)
                            ? null
                            : _openOutlookPair,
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
                constraints: const BoxConstraints(maxWidth: 200, minHeight: 44),
                padding: EdgeInsets.fromLTRB(showText ? 6 : 4, 4, 8, 4),
                decoration: AppPlatform.isCupertino
                    ? null
                    : BoxDecoration(
                        color: highlighted
                            ? scheme.onSurface.withValues(alpha: 0.03)
                            : scheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(
                            alpha: highlighted ? 0.95 : 0.75,
                          ),
                        ),
                      ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Avatar(initials: initials, size: 32),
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
                      child: AppIcon(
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

class _MenuSurface extends StatelessWidget {
  const _MenuSurface({required this.decoration, required this.child});

  final BoxDecoration decoration;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppPlatform.isCupertino
      ? LiquidGlass(radius: 26, style: LiquidGlassStyle.thick, child: child)
      : DecoratedBox(decoration: decoration, child: child);
}

class _UserMenuPanel extends StatelessWidget {
  const _UserMenuPanel({
    required this.fullName,
    required this.email,
    required this.role,
    required this.initials,
    required this.onOutlook,
    required this.onLogout,
  });

  final String fullName;
  final String email;
  final String role;
  final String? initials;
  final VoidCallback? onOutlook;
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
        child: _MenuSurface(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: isDark ? 0.8 : 1),
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: isDark ? 0.35 : 0.1),
                blurRadius: 28,
                offset: const Offset(0, 12),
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
                            onTap: () =>
                                localeController.setLocale(const Locale('ru')),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _LangButton(
                            label: s.languageEn,
                            selected: code == 'en',
                            onTap: () =>
                                localeController.setLocale(const Locale('en')),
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
                const _SnowfallRow(),
                const SizedBox(height: 6),
                if (onOutlook case final open?)
                  _MenuRow(
                    icon: Icons.mail_outline_rounded,
                    label: s.outlookLogin,
                    onTap: open,
                  ),
                _MenuRow(
                  icon: Icons.logout_rounded,
                  label: s.logout,
                  onTap: onLogout,
                  danger: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SnowfallRow extends StatelessWidget {
  const _SnowfallRow();

  @override
  Widget build(BuildContext context) {
    final festive = context.watch<FestiveController?>();
    if (festive == null || !festive.available) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 0, 0),
      child: MergeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.of(context).snowfall,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            Switch.adaptive(
              value: festive.enabled,
              onChanged: festive.setEnabled,
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatefulWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final bool danger;
  final String label;
  final VoidCallback onTap;

  @override
  State<_MenuRow> createState() => _MenuRowState();
}

class _MenuRowState extends State<_MenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = widget.danger ? scheme.error : scheme.onSurface;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: _hovered ? ink.withValues(alpha: 0.08) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              AppIcon(widget.icon, size: 18, color: ink),
              const SizedBox(width: 10),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: ink,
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
          : AppIcon(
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
