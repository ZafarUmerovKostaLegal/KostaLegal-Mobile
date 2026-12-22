import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.children,
    this.title,
    this.footer,
  });

  final String? title;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Band(),
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Text(
              title!,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          )
        else
          const SizedBox(height: 6),
        Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: Text(
              footer!,
              style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant),
            ),
          )
        else
          const SizedBox(height: 6),
      ],
    );
  }
}

class Band extends StatelessWidget {
  const Band({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(height: 10, color: ChatColors.of(context).band);
}
