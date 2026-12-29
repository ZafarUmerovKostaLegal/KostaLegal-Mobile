import 'package:flutter/material.dart';

import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_controls.dart';
import '../domain/entities/vacation_models.dart';
import '../domain/utils/vacation_logic.dart';

const vacationLateColor = Color(0xFFB45309);

Color absenceColor(AbsenceKey key) => switch (key) {
  AbsenceKey.annual => const Color(0xFF9C27FF),
  AbsenceKey.sick => const Color(0xFFFF1493),
  AbsenceKey.dayOff => const Color(0xFF2196F3),
  AbsenceKey.business => const Color(0xFF00C853),
  AbsenceKey.remote => const Color(0xFFC89200),
  AbsenceKey.redPass => const Color(0xFFFF1744),
  AbsenceKey.other => const Color(0xFF78909C),
};

IconData absenceIcon(AbsenceKey key) => switch (key) {
  AbsenceKey.annual => Icons.beach_access_rounded,
  AbsenceKey.sick => Icons.medical_services_outlined,
  AbsenceKey.dayOff => Icons.event_busy_rounded,
  AbsenceKey.business => Icons.flight_takeoff_rounded,
  AbsenceKey.remote => Icons.home_work_outlined,
  AbsenceKey.redPass => Icons.badge_outlined,
  AbsenceKey.other => Icons.event_note_outlined,
};

Color leaveColor(LeaveRequest r) =>
    absenceColor(absenceKeyOf(r.kind, r.kindCode));

Color toneColor(LeaveTone tone) => switch (tone) {
  LeaveTone.pending => const Color(0xFFD97706),
  LeaveTone.positive => const Color(0xFF16A34A),
  LeaveTone.negative => const Color(0xFFDC2626),
  LeaveTone.muted => const Color(0xFF64748B),
};

IconData toneIcon(LeaveTone tone) => switch (tone) {
  LeaveTone.pending => Icons.hourglass_top_rounded,
  LeaveTone.positive => Icons.check_circle_rounded,
  LeaveTone.negative => Icons.cancel_rounded,
  LeaveTone.muted => Icons.remove_circle_outline_rounded,
};

Color vacationSoft(BuildContext context, Color color) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return color.withValues(alpha: dark ? 0.22 : 0.11);
}

String vacationInitials(String name) {
  final parts = name
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty && RegExp(r'\p{L}', unicode: true).hasMatch(p))
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  final second = parts.length > 1 ? parts[1].characters.first : '';
  return (first + second).toUpperCase();
}

class LeaveStatusPill extends StatelessWidget {
  const LeaveStatusPill({super.key, required this.request, this.dense = false});

  final LeaveRequest request;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final tone = leaveTone(request.status);
    final color = toneColor(tone);
    final ink = context.readableInk(color);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 7 : 9, vertical: 3),
      decoration: BoxDecoration(
        color: vacationSoft(context, color),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(toneIcon(tone), size: dense ? 12 : 14, color: ink),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              leaveStatusLabel(request),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: dense ? 11 : 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AbsenceKindBadge extends StatelessWidget {
  const AbsenceKindBadge({super.key, required this.kindKey, this.size = 40});

  final AbsenceKey kindKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = absenceColor(kindKey);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: vacationSoft(context, color),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: AppIcon(
        absenceIcon(kindKey),
        size: size * 0.5,
        color: context.readableInk(color),
      ),
    );
  }
}

class VacationAvatar extends StatelessWidget {
  const VacationAvatar({
    super.key,
    required this.name,
    this.color,
    this.size = 36,
  });

  final String name;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color.alphaBlend(vacationSoft(context, c), scheme.surface),
        shape: BoxShape.circle,
      ),
      child: Text(
        vacationInitials(name),
        style: TextStyle(
          color: context.readableInk(c),
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

class VacationCard extends StatelessWidget {
  const VacationCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: color ?? scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class VacationSectionTitle extends StatelessWidget {
  const VacationSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class VacationMessage extends StatelessWidget {
  const VacationMessage({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) =>
      AppEmptyState(icon: icon, title: title, text: text, action: action);
}
