import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

abstract final class Adaptive {
  static const double splitBreakpoint = 760;

  static const double maxContentWidth = 880;

  static bool get isDesktop =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.linux;

  static bool get isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static bool get isApple =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= splitBreakpoint;
}
