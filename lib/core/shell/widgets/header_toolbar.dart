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
    final scheme = Theme.of(context).colorScheme;
    final showWordmark = MediaQuery.sizeOf(context).width >= 380;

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
              opacity: _pressed ? 0.7 : 1,
              duration: const Duration(milliseconds: 100),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    AppAssets.logo,
                    height: 28,
                    fit: BoxFit.contain,
                  ),
                  if (showWordmark) ...[
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kosta Legal',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                              height: 1.15,
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            s.brandSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              height: 1.2,
                              color: scheme.onSurfaceVariant.withValues(
                                alpha: 0.85,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
              icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              tooltip: dark ? s.themeLight : s.themeDark,
              onPressed: themeController.toggle,
            );
          },
        ),
        HeaderActionButton(
          icon: Icons.notifications_none_outlined,
          tooltip: s.notifications,
          onPressed: () {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(s.notificationsSoon)));
          },
        ),
        const SizedBox(width: 4),
        HeaderUserMenu(user: user, loading: loading),
      ],
    );
  }
}
