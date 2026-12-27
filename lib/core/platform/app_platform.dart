import 'package:flutter/foundation.dart';

abstract final class AppPlatform {
  static bool get isCupertino => defaultTargetPlatform == TargetPlatform.iOS;
}
