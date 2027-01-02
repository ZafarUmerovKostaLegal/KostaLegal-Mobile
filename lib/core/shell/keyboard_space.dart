import 'package:flutter/material.dart';

class KeyboardUnderlayScaffold extends StatelessWidget {
  const KeyboardUnderlayScaffold({super.key, required this.body});

  final Widget body;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight + media.viewInsets.bottom;
          return OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: height,
            maxHeight: height,
            child: MediaQuery(data: media, child: body),
          );
        },
      ),
    );
  }
}

class KeyboardSpace extends StatelessWidget {
  const KeyboardSpace({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: child,
    ),
  );
}
