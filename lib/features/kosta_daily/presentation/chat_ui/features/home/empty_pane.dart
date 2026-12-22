import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../widgets/kosta_logo.dart';

class EmptyPane extends StatelessWidget {
  const EmptyPane({
    super.key,
    required this.title,
    required this.subtitle,
    this.blank = false,
  });

  final String title;
  final String subtitle;

  final bool blank;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = ChatColors.of(context).background;
    if (blank) {
      return ColoredBox(color: background, child: const SizedBox.expand());
    }
    return ColoredBox(
      color: background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const KostaLogo(height: 88),
              const SizedBox(height: 22),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
