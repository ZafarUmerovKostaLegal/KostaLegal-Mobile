import 'package:flutter/material.dart';

import '../../../core/platform/app_platform.dart';

class SantaButton extends StatelessWidget {
  const SantaButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF8FD3AC)
          : const Color(0xFF1F5A3C),
      backgroundColor: const Color(0xFF2F8F5F).withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      minimumSize: const Size(0, 40),
      shape: AppPlatform.isCupertino
          ? const StadiumBorder()
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Text('🎄  $label', style: const TextStyle(fontSize: 13)),
  );
}
