import 'package:flutter/material.dart';

class MicrosoftLogo extends StatelessWidget {
  const MicrosoftLogo({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    final tileSize = size / 2 - 1;

    return SizedBox(
      width: size,
      height: size,
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          _MicrosoftTile(color: const Color(0xFFF25022), size: tileSize),
          _MicrosoftTile(color: const Color(0xFF7FBA00), size: tileSize),
          _MicrosoftTile(color: const Color(0xFF00A4EF), size: tileSize),
          _MicrosoftTile(color: const Color(0xFFFFB900), size: tileSize),
        ],
      ),
    );
  }
}

class _MicrosoftTile extends StatelessWidget {
  const _MicrosoftTile({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ColoredBox(color: color),
    );
  }
}
