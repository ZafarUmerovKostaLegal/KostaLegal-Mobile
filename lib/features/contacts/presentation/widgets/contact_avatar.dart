import 'package:flutter/material.dart';

import '../../../../core/widgets/app_avatar.dart';
import '../../domain/contacts_logic.dart';

class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    super.key,
    required this.name,
    this.picture,
    this.size = 42,
  });

  final String name;
  final String? picture;
  final double size;

  @override
  Widget build(BuildContext context) => AppAvatar(
    initials: contactInitials(name),
    hue: contactHue(name),
    picture: picture,
    size: size,
  );
}
