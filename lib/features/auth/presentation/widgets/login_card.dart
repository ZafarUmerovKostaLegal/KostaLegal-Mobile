import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/liquid_glass.dart';
import 'kosta_logo.dart';
import 'microsoft_login_button.dart';

class LoginCard extends StatefulWidget {
  const LoginCard({
    super.key,
    required this.padding,
    required this.isLoading,
    required this.logoHeight,
    required this.onLogin,
  });

  final EdgeInsets padding;
  final bool isLoading;
  final double logoHeight;
  final VoidCallback onLogin;

  @override
  State<LoginCard> createState() => _LoginCardState();
}

class _LoginCardState extends State<LoginCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 640),
    );
    _opacity = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.05, 1, curve: Curves.easeOutCubic),
      ),
    );
    _slide = Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.05, 1, curve: Curves.easeOutCubic),
          ),
        );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: SlideTransition(
      position: _slide,
      child: _LoginCardContent(
        padding: widget.padding,
        isLoading: widget.isLoading,
        logoHeight: widget.logoHeight,
        onLogin: widget.onLogin,
      ),
    ),
  );
}

class _LoginCardContent extends StatelessWidget {
  const _LoginCardContent({
    required this.padding,
    required this.isLoading,
    required this.logoHeight,
    required this.onLogin,
  });

  final EdgeInsets padding;
  final bool isLoading;
  final double logoHeight;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return _CardSurface(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: isDark ? 0.7 : 1),
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.shadow.withValues(alpha: isDark ? 0.28 : 0.04),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: KostaLogo(height: logoHeight)),
            const SizedBox(height: 18),
            Text(
              'Вход в портал',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                height: 1.25,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Используйте корпоративный аккаунт\nMicrosoft 365 для продолжения',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                height: 1.45,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.92),
              ),
            ),
            const SizedBox(height: 24),
            MicrosoftLoginButton(isLoading: isLoading, onPressed: onLogin),
            const SizedBox(height: 18),
            Divider(
              height: 1,
              color: colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 6),
            const _SupportFooter(),
          ],
        ),
      ),
    );
  }
}

class _CardSurface extends StatelessWidget {
  const _CardSurface({required this.decoration, required this.child});

  final BoxDecoration decoration;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppPlatform.isCupertino
      ? LiquidGlass(radius: 34, child: child)
      : DecoratedBox(decoration: decoration, child: child);
}

class _SupportFooter extends StatelessWidget {
  const _SupportFooter();

  Future<void> _write(BuildContext context) async {
    try {
      final uri = Uri(scheme: 'mailto', path: AppStrings.supportEmail);
      if (await launchUrl(uri)) return;
    } on PlatformException {
    } on MissingPluginException {}
    if (!context.mounted) return;
    context.showAppMessage('Напишите на ${AppStrings.supportEmail}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85);

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Проблемы со входом? ',
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: muted,
            height: 1.35,
          ),
        ),
        TextButton(
          onPressed: () => _write(context),
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            textStyle: theme.textTheme.bodySmall?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          child: const Text('Обратитесь в IT-службу'),
        ),
      ],
    );
  }
}
