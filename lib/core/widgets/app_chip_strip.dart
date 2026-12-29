import 'package:flutter/material.dart';

import '../layout/responsive_layout.dart';

class AppChipStrip extends StatelessWidget {
  const AppChipStrip({super.key, required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final inset = padding ?? PageInsets.horizontal(context);
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: EdgeInsets.only(top: inset.top, bottom: inset.bottom),
        child: SizedBox(
          height: 40,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.only(left: inset.left, right: inset.right),
            child: Row(spacing: 8, children: children),
          ),
        ),
      ),
    );
  }
}
