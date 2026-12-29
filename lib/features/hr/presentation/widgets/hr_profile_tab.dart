import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/hr_logic.dart';
import '../bloc/hr_people_cubit.dart';
import '../hr_ui.dart';
import '../photo_crop.dart';
import 'hr_photo_actions.dart';

class HrProfileTab extends StatefulWidget {
  const HrProfileTab({super.key, required this.env, required this.user});

  final HrEnv env;
  final AdminUser user;

  @override
  State<HrProfileTab> createState() => _HrProfileTabState();
}

class _HrProfileTabState extends State<HrProfileTab> {
  String? _missing;

  Future<void> _copy(String value, String notice) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) context.showAppMessage(notice);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final people = context.watch<HrPeopleCubit>().state;
    final version = people.photos[user.id];
    final rows = people.extensions;
    final extension = rows == null ? null : hrExtension(user, rows);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Identity(
          env: widget.env,
          user: user,
          version: version,
          missing: version != null && _missing == version,
          onMissing: () => setState(() => _missing = version),
        ),
        const SizedBox(height: 14),
        const AppSectionTitle('Контакты'),
        _Facts([
          _Fact(
            icon: Icons.mail_outline_rounded,
            label: 'Корпоративная почта',
            value: user.email,
            empty: 'Не указана',
            onTap: user.email.isEmpty
                ? null
                : () => writeMail(context, user.email),
            copyTooltip: 'Скопировать почту',
            onCopy: () => _copy(user.email, 'Почта скопирована'),
          ),
          _Fact(
            icon: Icons.call_outlined,
            label: 'Внутренний номер',
            value: extension == null ? '' : 'доб. $extension',
            empty: rows == null
                ? 'Справочник номеров не загрузился'
                : 'Не найден в справочнике АТС',
            copyTooltip: 'Скопировать номер',
            onCopy: () => _copy(extension ?? '', 'Номер скопирован'),
          ),
        ]),
        const SizedBox(height: 14),
        const AppSectionTitle('Работа'),
        _Facts([
          _Fact(
            icon: Icons.verified_user_outlined,
            label: 'Доступ к системе',
            value: user.role,
            empty: 'Не указан',
          ),
          _Fact(
            icon: Icons.badge_outlined,
            label: 'Роль в учёте времени',
            value: user.ttRole == TimeTrackingRole.none
                ? ''
                : user.ttRole.label,
            empty: 'Не назначена',
          ),
          _Fact(
            icon: Icons.schedule_rounded,
            label: 'Недельная ёмкость',
            value: _hours(user.weeklyCapacity),
            empty: 'Не задана',
          ),
        ]),
        const SizedBox(height: 14),
        const AppSectionTitle('Учётная запись'),
        _Facts([
          _Fact(
            icon: Icons.event_available_outlined,
            label: 'В системе с',
            value: user.createdAt == null ? '' : hrDate(user.createdAt),
            empty: 'Нет данных',
          ),
          _Fact(
            icon: Icons.update_rounded,
            label: 'Обновлён',
            value: user.updatedAt == null ? '' : hrDate(user.updatedAt),
            empty: 'Нет данных',
          ),
        ]),
      ],
    );
  }
}

String _hours(double? capacity) => capacity == null
    ? ''
    : '${capacity == capacity.roundToDouble() ? capacity.round() : '$capacity'.replaceAll('.', ',')} ч';

class _Identity extends StatelessWidget {
  const _Identity({
    required this.env,
    required this.user,
    required this.version,
    required this.missing,
    required this.onMissing,
  });

  final HrEnv env;
  final AdminUser user;
  final String? version;
  final bool missing;
  final VoidCallback onMissing;

  Future<void> _enlarge(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: AspectRatio(
          aspectRatio: photoAspect,
          child: Semantics(
            button: true,
            label: 'Закрыть фото',
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: HrPhoto(
                photos: env.photos,
                user: user,
                version: version,
                hero: true,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final photo = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SizedBox(
          width: 144,
          child: AspectRatio(
            aspectRatio: photoAspect,
            child: HrPhoto(
              photos: env.photos,
              user: user,
              version: version,
              hero: true,
              onMissing: onMissing,
            ),
          ),
        ),
      ),
    );
    return AdminCard(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 84,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    scheme.primary.withValues(alpha: 0.24),
                    scheme.primary.withValues(alpha: 0.07),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 22, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: version == null || missing
                      ? photo
                      : Tooltip(
                          message: 'Открыть фото',
                          child: GestureDetector(
                            onTap: () => _enlarge(context),
                            child: photo,
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Text(
                  user.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 21,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hrPosition(user),
                  textAlign: TextAlign.center,
                  style: adminNoteStyle(context).copyWith(fontSize: 14),
                ),
                if (missing) ...[
                  const SizedBox(height: 10),
                  const AppHint(
                    'Не удалось показать фото. Если файл потерян, загрузите '
                    'снимок ещё раз.',
                    error: true,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (user.email.isNotEmpty) ...[
                      Expanded(
                        child: _Action(
                          icon: Icons.mail_outline_rounded,
                          label: 'Написать',
                          filled: true,
                          onPressed: () => writeMail(context, user.email),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: _Action(
                        icon: Icons.photo_camera_outlined,
                        label: version == null
                            ? 'Загрузить фото'
                            : 'Сменить фото',
                        onPressed: () => pickHrPhoto(context, env),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = appButtonStyle.copyWith(
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 10),
      ),
    );
    final child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 18),
          const SizedBox(width: 7),
          Text(label),
        ],
      ),
    );
    return SizedBox(
      height: 44,
      child: filled
          ? FilledButton(onPressed: onPressed, style: style, child: child)
          : OutlinedButton(onPressed: onPressed, style: style, child: child),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.facts);

  final List<_Fact> facts;

  @override
  Widget build(BuildContext context) => AdminCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (index, fact) in facts.indexed) ...[
          if (index > 0)
            Divider(
              height: 1,
              indent: 60,
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
          fact,
        ],
      ],
    ),
  );
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.label,
    required this.value,
    required this.empty,
    this.onTap,
    this.onCopy,
    this.copyTooltip,
  });

  final IconData icon;
  final String label;
  final String value;
  final String empty;
  final VoidCallback? onTap;
  final VoidCallback? onCopy;
  final String? copyTooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          children: [
            AppSheetIconTile(icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: adminNoteStyle(context)),
                  const SizedBox(height: 1),
                  Text(
                    value.isEmpty ? empty : value,
                    style: adminTitleStyle(context).copyWith(
                      fontWeight: value.isEmpty
                          ? FontWeight.w500
                          : FontWeight.w600,
                      color: value.isEmpty
                          ? scheme.onSurfaceVariant
                          : onTap == null
                          ? null
                          : scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            if (onCopy != null && value.isNotEmpty)
              IconButton(
                onPressed: onCopy,
                tooltip: copyTooltip,
                icon: AppIcon(
                  Icons.copy_rounded,
                  size: 19,
                  color: scheme.onSurfaceVariant,
                ),
              )
            else
              const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}
