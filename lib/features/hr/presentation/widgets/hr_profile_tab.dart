import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final user = widget.user;
    final people = context.watch<HrPeopleCubit>().state;
    final version = people.photos[user.id];
    final rows = people.extensions;
    final extension = rows == null ? null : hrExtension(user, rows);
    final capacity = user.weeklyCapacity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: AspectRatio(
              aspectRatio: photoAspect,
              child: HrPhoto(
                photos: widget.env.photos,
                user: user,
                version: version,
                hero: true,
                onMissing: () => setState(() => _missing = version),
              ),
            ),
          ),
        ),
        if (version != null && _missing == version) ...[
          const SizedBox(height: 8),
          const AppHint(
            'Не удалось показать фото. Если файл потерян, загрузите снимок '
            'ещё раз.',
            error: true,
          ),
        ],
        const SizedBox(height: 14),
        Text(
          user.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          hrPosition(user),
          textAlign: TextAlign.center,
          style: adminNoteStyle(context).copyWith(fontSize: 14),
        ),
        const SizedBox(height: 8),
        Center(child: HrRoleTag(user: user)),
        const SizedBox(height: 12),
        Center(
          child: OutlinedButton.icon(
            onPressed: () => pickHrPhoto(context, widget.env),
            icon: const AppIcon(Icons.photo_camera_outlined, size: 18),
            label: Text(version == null ? 'Загрузить фото' : 'Сменить фото'),
          ),
        ),
        const SizedBox(height: 16),
        AdminCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              _Fact(
                label: 'Корпоративная почта',
                value: user.email,
                onTap: user.email.isEmpty
                    ? null
                    : () => writeMail(context, user.email),
              ),
              _Fact(
                label: 'Внутренний номер',
                value: rows == null
                    ? 'Справочник номеров не загрузился'
                    : extension == null
                    ? 'Не найден в справочнике АТС'
                    : 'доб. $extension',
              ),
              _Fact(label: 'Должность', value: user.position ?? ''),
              _Fact(label: 'Доступ к системе', value: user.role),
              _Fact(
                label: 'Роль в учёте времени',
                value: user.ttRole == TimeTrackingRole.none
                    ? ''
                    : user.ttRole.label,
              ),
              _Fact(
                label: 'Недельная ёмкость',
                value: capacity == null
                    ? ''
                    : '${capacity == capacity.roundToDouble() ? capacity.round() : '$capacity'.replaceAll('.', ',')} ч',
              ),
              _Fact(label: 'В системе с', value: hrDate(user.createdAt)),
              _Fact(
                label: 'Обновлён',
                value: hrDate(user.updatedAt),
                last: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    required this.value,
    this.onTap,
    this.last = false,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          border: last
              ? null
              : Border(
                  bottom: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: adminNoteStyle(context)),
                  const SizedBox(height: 2),
                  Text(
                    value.isEmpty ? '—' : value,
                    style: adminTitleStyle(context).copyWith(
                      fontWeight: FontWeight.w600,
                      color: onTap == null ? null : scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              AppIcon(
                Icons.mail_outline_rounded,
                size: 18,
                color: scheme.primary,
              ),
          ],
        ),
      ),
    );
  }
}
