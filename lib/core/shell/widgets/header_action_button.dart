import 'package:flutter/material.dart';

import '../../widgets/app_icon.dart';
import '../../platform/app_platform.dart';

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
    final highlighted = widget.active || _hovered || _pressed;
    final color = widget.active
        ? scheme.primary
        : highlighted || AppPlatform.isCupertino
        ? scheme.onSurface
        : scheme.onSurfaceVariant;

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onPressed,
          child: SizedBox(
            width: AppPlatform.isCupertino ? 44 : 40,
            height: AppPlatform.isCupertino ? 44 : 40,
            child: AnimatedOpacity(
              opacity: _pressed ? 0.55 : 1,
              duration: const Duration(milliseconds: 100),
              child: AppIcon(widget.icon, size: 22, color: color),
            ),
          ),
        ),
      ),
    );
  }
}
