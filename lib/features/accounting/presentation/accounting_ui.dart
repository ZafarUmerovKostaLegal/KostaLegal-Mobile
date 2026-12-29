import 'package:flutter/material.dart';

import '../../../core/widgets/app_controls.dart';
import '../domain/invoice_registry.dart';

class ToneColors {
  const ToneColors(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

ToneColors registryToneColors(BuildContext context, RegistryTone tone) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  ToneColors of(Color c) => ToneColors(
    Color.alphaBlend(c.withValues(alpha: dark ? 0.24 : 0.12), scheme.surface),
    dark
        ? Color.lerp(c, Colors.white, 0.35)!
        : Color.lerp(c, Colors.black, 0.25)!,
  );
  return switch (tone) {
    RegistryTone.empty || RegistryTone.legacy => ToneColors(
      scheme.surfaceContainerHighest,
      scheme.onSurfaceVariant,
    ),
    RegistryTone.draft => of(const Color(0xFF64748B)),
    RegistryTone.review => of(const Color(0xFFD97706)),
    RegistryTone.sent => of(const Color(0xFF0284C7)),
    RegistryTone.issued => of(const Color(0xFF4F46E5)),
    RegistryTone.transit => of(const Color(0xFF0D9488)),
    RegistryTone.partial => of(const Color(0xFFEA580C)),
    RegistryTone.paid => of(const Color(0xFF16A34A)),
    RegistryTone.olga => of(const Color(0xFF9333EA)),
    RegistryTone.overdue => of(const Color(0xFFDC2626)),
    RegistryTone.canceled => of(const Color(0xFF475569)),
  };
}

class RegistryStatusChip extends StatelessWidget {
  const RegistryStatusChip({
    super.key,
    required this.status,
    this.dense = false,
  });

  final String status;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final label = normalizeRegistryStatus(status);
    final colors = registryToneColors(context, registryToneOf(status));
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: dense ? 3 : 5),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label.isEmpty ? 'Без статуса' : label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: colors.foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class AccountingMessage extends StatelessWidget {
  const AccountingMessage({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) =>
      AppEmptyState(icon: icon, title: title, text: text, action: action);
}

InputDecoration accountingFieldDecoration(
  BuildContext context, {
  String? hint,
  Widget? prefixIcon,
  Widget? suffixIcon,
}) => appInputDecoration(
  context,
  hint ?? '',
  suffix: suffixIcon,
).copyWith(prefixIcon: prefixIcon);

class AccountingFieldLabel extends StatelessWidget {
  const AccountingFieldLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
