import 'package:flutter/material.dart';

import '../platform/app_platform.dart';

BorderSide? appCheckSide(BuildContext context) {
  if (!AppPlatform.isCupertino) return null;
  final color = Theme.of(context).colorScheme.onSurfaceVariant;
  return WidgetStateBorderSide.resolveWith(
    (states) => states.contains(WidgetState.selected)
        ? const BorderSide(color: Colors.transparent, width: 0)
        : BorderSide(color: color.withValues(alpha: 0.7), width: 1.5),
  );
}
