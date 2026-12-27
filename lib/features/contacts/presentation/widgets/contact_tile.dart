import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/contacts_models.dart';
import 'contact_avatar.dart';

class ContactTile extends StatelessWidget {
  const ContactTile({
    super.key,
    required this.card,
    this.isYou = false,
    this.onTap,
    this.onCall,
    this.onMail,
  });

  final ContactCard card;
  final bool isYou;
  final VoidCallback? onTap;
  final VoidCallback? onCall;
  final VoidCallback? onMail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
            child: Row(
              children: [
                ContactAvatar(name: card.name, picture: card.picture),
                const SizedBox(width: 12),
                Expanded(child: _identity(scheme)),
                if (onMail != null)
                  IconButton(
                    onPressed: onMail,
                    tooltip: 'Написать',
                    icon: AppIcon(
                      Icons.mail_outline_rounded,
                      size: 21,
                      color: scheme.primary,
                    ),
                  ),
                if (onCall != null)
                  IconButton(
                    onPressed: onCall,
                    tooltip: 'Позвонить',
                    icon: AppIcon(
                      Icons.call_outlined,
                      size: 21,
                      color: scheme.primary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _identity(ColorScheme scheme) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Flexible(
            child: Text(
              card.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
          if (isYou) ...[
            const SizedBox(width: 6),
            AppTag(label: 'Вы', color: scheme.primary),
          ],
        ],
      ),
      if (card.subtitle.isNotEmpty) ...[
        const SizedBox(height: 2),
        Text(
          card.isPrimary ? '${card.subtitle} · основной' : card.subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    ],
  );
}
