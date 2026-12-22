import 'package:flutter/material.dart';

enum TimesheetDensity { comfortable, compact, tiny }

abstract final class TimesheetLayoutDensity {
  static TimesheetDensity of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final h = size.height;
    final w = size.width;
    if (h < 640 || w < 340) return TimesheetDensity.tiny;
    if (h < 740 || w < 380) return TimesheetDensity.compact;
    return TimesheetDensity.comfortable;
  }
}
