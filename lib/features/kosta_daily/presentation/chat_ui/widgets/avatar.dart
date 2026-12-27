import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../../core/widgets/app_icon.dart';
import '../core/theme/app_theme.dart';
import '../models/models.dart';

class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.label,
    required this.color,
    this.size = 54,
    this.online = false,
    this.icon,
    this.imagePath,
  });

  factory Avatar.chat(Chat chat, {double size = 54, bool showOnline = true}) {
    return Avatar(
      label: chat.title,
      color: chat.color,
      size: size,
      online: showOnline && chat.isOnline,
      imagePath: chat.avatarPath,
      icon: switch (chat.type) {
        ChatType.saved => Icons.bookmark_outline_rounded,
        ChatType.channel => Icons.campaign_outlined,
        _ => null,
      },
    );
  }

  factory Avatar.user(
    AppUser user, {
    double size = 54,
    bool showOnline = true,
  }) {
    return Avatar(
      label: user.name,
      color: user.color,
      size: size,
      online: showOnline && user.online,
    );
  }

  final String label;
  final Color color;
  final double size;
  final bool online;
  final IconData? icon;

  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final dot = (size * 0.27).clamp(10.0, 16.0).toDouble();
    final path = imagePath;

    final Widget fallback = Center(
      child: icon != null
          ? AppIcon(icon, color: Colors.white, size: size * 0.48)
          : Text(
              initialsOf(label),
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.36,
                fontWeight: FontWeight.w600,
                height: 1,
              ),
            ),
    );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipOval(
            child: ColoredBox(
              color: color,
              child: SizedBox(
                width: size,
                height: size,
                child: path == null
                    ? fallback
                    : Image.file(
                        File(path),
                        fit: BoxFit.cover,
                        cacheWidth: (size * 3).round(),
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) => fallback,
                      ),
              ),
            ),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: ChatColors.of(context).online,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.surface,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
