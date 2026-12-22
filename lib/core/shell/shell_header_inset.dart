import 'package:flutter/widgets.dart';

class ShellHeaderInset extends InheritedWidget {
  const ShellHeaderInset({
    super.key,
    required this.height,
    required this.statusBar,
    required super.child,
  });

  final double height;
  final double statusBar;

  static ShellHeaderInset? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellHeaderInset>();

  @override
  bool updateShouldNotify(ShellHeaderInset oldWidget) =>
      height != oldWidget.height || statusBar != oldWidget.statusBar;
}
