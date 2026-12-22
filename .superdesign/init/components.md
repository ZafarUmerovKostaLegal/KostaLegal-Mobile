# Shared UI primitives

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

## kosta_logo
- File: `lib/features/auth/presentation/widgets/kosta_logo.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../core/constants/assets.dart';

class KostaLogo extends StatelessWidget {
  const KostaLogo({super.key, this.height = 72});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      AppAssets.logo,
      height: height,
      fit: BoxFit.contain,
    );
  }
}

```


