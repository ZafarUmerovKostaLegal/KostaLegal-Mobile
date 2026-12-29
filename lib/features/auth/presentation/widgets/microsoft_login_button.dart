import 'package:flutter/material.dart';

import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import 'microsoft_logo.dart';

class MicrosoftLoginButton extends StatelessWidget {
  const MicrosoftLoginButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
  });

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final cupertino = AppPlatform.isCupertino;
    return Material(
      color: cupertino ? colorScheme.primary : colorScheme.surface,
      shape: cupertino
          ? const StadiumBorder()
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: colorScheme.outlineVariant.withValues(
                  alpha: isDark ? 0.9 : 1,
                ),
              ),
            ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isLoading ? null : onPressed,
        child: SizedBox(
          width: double.infinity,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: cupertino ? 52 : 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Center(
                child: isLoading
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: AppSpinner(
                          strokeWidth: 2,
                          color: cupertino
                              ? colorScheme.onPrimary
                              : colorScheme.primary,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const MicrosoftLogo(size: 18),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Войти через Microsoft',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontSize: cupertino ? 17 : 14,
                                fontWeight: cupertino
                                    ? FontWeight.w600
                                    : FontWeight.w600,
                                letterSpacing: cupertino ? -0.4 : 0.1,
                                color: cupertino
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurface,
                              ),
                              textAlign: TextAlign.center,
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
