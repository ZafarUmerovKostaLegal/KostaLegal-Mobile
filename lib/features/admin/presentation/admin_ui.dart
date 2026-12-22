import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_controls.dart';
import '../../contacts/domain/contacts_logic.dart';
import '../domain/admin_logic.dart';
import '../domain/admin_models.dart';

const adminNeutral = Color(0xFF64748B);
const adminDanger = Color(0xFFDC2626);
const adminSuccess = Color(0xFF16A34A);
const adminWarning = Color(0xFFD97706);

String _roleKey(String role) => role.trim().toLowerCase().replaceAll('ё', 'е');

Color roleColor(String role) => switch (_roleKey(role)) {
  'главный администратор' => const Color(0xFFBE123C),
  'администратор' => const Color(0xFF4F46E5),
  'it отдел' => const Color(0xFF0891B2),
  'партнер' => adminWarning,
  'офис менеджер' => adminSuccess,
  _ => adminNeutral,
};

IconData roleIcon(String role) => switch (_roleKey(role)) {
  'главный администратор' => Icons.workspace_premium_outlined,
  'администратор' => Icons.admin_panel_settings_outlined,
  'it отдел' => Icons.computer_rounded,
  'партнер' => Icons.handshake_outlined,
  'офис менеджер' => Icons.storefront_outlined,
  _ => Icons.person_outline_rounded,
};

extension TimeTrackingRoleUi on TimeTrackingRole {
  Color get color => switch (this) {
    TimeTrackingRole.none => adminNeutral,
    TimeTrackingRole.user => const Color(0xFF0891B2),
    TimeTrackingRole.manager => const Color(0xFF7C3AED),
  };

  IconData get icon => switch (this) {
    TimeTrackingRole.none => Icons.timer_off_outlined,
    TimeTrackingRole.user => Icons.timer_outlined,
    TimeTrackingRole.manager => Icons.manage_history_rounded,
  };
}

class AdminAvatar extends StatelessWidget {
  const AdminAvatar({super.key, required this.user, this.size = 42});

  final AdminUser user;
  final double size;

  @override
  Widget build(BuildContext context) => AppAvatar(
    initials: userInitials(user),
    hue: contactHue(user.title),
    picture: user.picture,
    size: size,
  );
}

class AdminCard extends StatelessWidget {
  const AdminCard({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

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
        child: Padding(
          padding: padding ?? const EdgeInsets.all(12),
          child: child,
        ),
      ),
    );
  }
}

class AdminStat {
  const AdminStat(this.value, this.label, [this.color]);

  final String value;
  final String label;
  final Color? color;
}

class AdminStats extends StatelessWidget {
  const AdminStats(this.stats, {super.key});

  final List<AdminStat> stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(
        children: [
          for (final (index, stat) in stats.indexed) ...[
            if (index > 0)
              VerticalDivider(
                width: 9,
                thickness: 1,
                color: scheme.outlineVariant,
              ),
            Expanded(
              child: MergeSemantics(
                child: Column(
                  children: [
                    Text(
                      stat.value,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 18,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: stat.color == null
                            ? scheme.onSurface
                            : context.readableInk(stat.color!),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stat.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

TextStyle adminTitleStyle(BuildContext context) => TextStyle(
  fontSize: 14.5,
  fontWeight: FontWeight.w700,
  color: Theme.of(context).colorScheme.onSurface,
);

TextStyle adminNoteStyle(BuildContext context) => TextStyle(
  fontSize: 12.5,
  height: 1.35,
  fontWeight: FontWeight.w500,
  color: Theme.of(context).colorScheme.onSurfaceVariant,
);

const adminLinkStyle = ButtonStyle(
  visualDensity: VisualDensity.compact,
  padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6)),
  textStyle: WidgetStatePropertyAll(
    TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
    ),
  ),
);

class ProgressSlot extends StatelessWidget {
  const ProgressSlot({super.key, required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 10,
    child: Align(
      alignment: Alignment.bottomCenter,
      child: active ? const LinearProgressIndicator(minHeight: 2) : null,
    ),
  );
}

Future<void> writeMail(BuildContext context, String email) async {
  var opened = false;
  try {
    opened = await launchUrl(
      Uri(scheme: 'mailto', path: email),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    context.showAppMessage('Не нашли почтовое приложение');
  }
}
