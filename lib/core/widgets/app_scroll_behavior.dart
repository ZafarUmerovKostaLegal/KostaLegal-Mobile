import 'package:flutter/cupertino.dart' show CupertinoScrollbar;
import 'package:flutter/material.dart';

import '../platform/app_platform.dart';

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (!AppPlatform.isCupertino ||
        axisDirectionToAxis(details.direction) == Axis.horizontal) {
      return super.buildScrollbar(context, child, details);
    }
    return CupertinoScrollbar(controller: details.controller, child: child);
  }
}
