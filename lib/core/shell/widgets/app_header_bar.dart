import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../features/auth/domain/entities/user.dart';
import '../../constants/assets.dart';
import '../../platform/app_platform.dart';
import '../../widgets/liquid_glass.dart';
import '../../widgets/press_scale.dart';
import '../../i18n/app_strings.dart';
import '../../router/app_routes.dart';
import '../../theme/system_ui.dart';
import 'header_action_button.dart';
import 'header_toolbar.dart';

class AppHeaderBar extends StatelessWidget {
  const AppHeaderBar({
    super.key,
    required this.isHome,
    required this.title,
    required this.user,
    required this.loading,
    required this.onBack,
    this.brandSection = false,
  });

  final bool isHome;
  final String title;
  final User? user;
  final bool loading;
  final VoidCallback onBack;

  final bool brandSection;

  static double get barHeight => AppPlatform.isCupertino ? 56 : 64;
  static const double _dividerHeight = 1;

  static double preferredHeight(BuildContext context) =>
      barHeight + _dividerHeight + MediaQuery.paddingOf(context).top;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = AppStrings.of(context);
    final topInset = MediaQuery.paddingOf(context).top;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    if (AppPlatform.isCupertino) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppSystemUi.overlayFor(brightness),
        child: _GlassHeader(
          title: title,
          isHome: isHome,
          onBack: onBack,
          user: user,
          loading: loading,
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppSystemUi.overlayFor(brightness),
      child: Material(
        color: scheme.surface.withValues(alpha: isDark ? 1 : 0.97),
        elevation: 0,
        shadowColor: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.85),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: isDark ? 0.25 : 0.04),
                blurRadius: 0,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: topInset),
              SizedBox(
                height: barHeight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: _LeadingSwitcher(
                          isHome: isHome,
                          id: isHome ? '' : title,
                          child: isHome
                              ? const HeaderBrand()
                              : brandSection
                              ? _BrandSectionLeading(
                                  title: title,
                                  homeAria: s.homeAria,
                                )
                              : _SectionLeading(
                                  title: title,
                                  onBack: onBack,
                                  homeAria: s.homeAria,
                                ),
                        ),
                      ),
                      HeaderToolbarActions(user: user, loading: loading),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlassHeader extends StatelessWidget {
  const _GlassHeader({
    required this.title,
    required this.isHome,
    required this.onBack,
    required this.user,
    required this.loading,
  });

  final String title;
  final bool isHome;
  final VoidCallback onBack;
  final User? user;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.72, 1],
          colors: [
            background,
            background.withValues(alpha: 0.95),
            background.withValues(alpha: 0),
          ],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            MediaQuery.paddingOf(context).top,
            16,
            0,
          ),
          child: Row(
            children: [
              if (!isHome) ...[
                PressScale(
                  scale: 1.08,
                  child: LiquidGlass(
                    width: 44,
                    height: 44,
                    child: HeaderActionButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onPressed: onBack,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: _LeadingSwitcher(
                  isHome: isHome,
                  id: isHome ? '' : title,
                  child: isHome
                      ? const HeaderBrand()
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 8),
              LiquidGlass(
                height: 44,
                child: HeaderToolbarActions(user: user, loading: loading),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeadingSwitcher extends StatelessWidget {
  const _LeadingSwitcher({
    required this.isHome,
    required this.id,
    required this.child,
  });

  final bool isHome;
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        switchInCurve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
        switchOutCurve: const Interval(0.3, 1, curve: Curves.easeInCubic),
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [
            for (final child in previous) IgnorePointer(child: child),
            ?current,
          ],
        ),
        transitionBuilder: (child, animation) {
          final home = child.key == const ValueKey('home');
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(home ? -0.12 : 0.12, 0),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(isHome ? 'home' : 'section-$id'),
          child: child,
        ),
      ),
    );
  }
}

class _BrandSectionLeading extends StatelessWidget {
  const _BrandSectionLeading({required this.title, required this.homeAria});

  final String title;
  final String homeAria;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(
        message: homeAria,
        child: GestureDetector(
          onTap: () => context.go(AppRoutes.home),
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset(AppAssets.logo, height: 28, fit: BoxFit.contain),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    height: 1.1,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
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
        const SizedBox(width: 10),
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
