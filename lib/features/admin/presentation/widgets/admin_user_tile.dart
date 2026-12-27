import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';

class AdminUserTile extends StatelessWidget {
  const AdminUserTile({
    super.key,
    required this.user,
    required this.onTap,
    this.isYou = false,
    this.busy = false,
  });

  final AdminUser user;
  final VoidCallback onTap;
  final bool isYou;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Row(
        children: [
          Opacity(
            opacity: user.active ? 1 : 0.5,
            child: AdminAvatar(user: user),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isYou ? '${user.title} (вы)' : user.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: adminTitleStyle(context),
                ),
                const SizedBox(height: 1),
                Text(
                  user.position ?? 'Должность не указана',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: adminNoteStyle(context),
                ),
                const SizedBox(height: 6),
                AdminUserTags(user: user),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (busy)
            const SizedBox.square(
              dimension: 18,
              child: AppSpinner(strokeWidth: 2),
            )
          else
            AppIcon(
              Icons.chevron_right_rounded,
              size: 20,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
        ],
      ),
    );
  }
}

class AdminUserTags extends StatelessWidget {
  const AdminUserTags({super.key, required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 5,
    children: [
      if (user.role.isNotEmpty)
        AppTag(label: user.role, color: roleColor(user.role)),
      if (user.ttRole != TimeTrackingRole.none)
        AppTag(
          label: 'Время: ${user.ttRole.label.toLowerCase()}',
          color: user.ttRole.color,
          icon: user.ttRole.icon,
        ),
      if (user.manual)
        const AppTag(
          label: 'Без входа в систему',
          color: adminNeutral,
          icon: Icons.no_accounts_outlined,
        ),
      if (user.blocked)
        const AppTag(
          label: 'Заблокирован',
          color: adminDanger,
          icon: Icons.lock_outline_rounded,
        ),
      if (user.archived)
        const AppTag(
          label: 'В архиве',
          color: adminNeutral,
          icon: Icons.archive_outlined,
        ),
    ],
  );
}
