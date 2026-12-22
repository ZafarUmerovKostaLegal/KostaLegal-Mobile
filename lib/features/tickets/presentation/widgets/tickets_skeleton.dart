import 'package:flutter/material.dart';

class TicketsSkeleton extends StatelessWidget {
  const TicketsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: _bone(scheme, height: 64)),
              const SizedBox(width: 8),
              Expanded(child: _bone(scheme, height: 64)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _bone(scheme, height: 64)),
              const SizedBox(width: 8),
              Expanded(child: _bone(scheme, height: 64)),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(child: _bone(scheme, height: double.infinity)),
        ],
      ),
    );
  }

  Widget _bone(ColorScheme scheme, {required double height}) {
    return Container(
      height: height == double.infinity ? null : height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}
