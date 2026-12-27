import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/admin_users_cubit.dart';

Future<void> showAdminUserSheet(
  BuildContext context, {
  required AdminUser user,
  required ValueChanged<int> onOpenCard,
}) {
  final cubit = context.read<AdminUsersCubit>();
  return showAppSheet<void>(
    context: context,
    builder: (sheetContext) => BlocProvider.value(
      value: cubit,
      child: _UserSheet(
        initial: user,
        onOpenCard: () {
          Navigator.pop(sheetContext);
          onOpenCard(user.id);
        },
      ),
    ),
  );
}

class _UserSheet extends StatefulWidget {
  const _UserSheet({required this.initial, required this.onOpenCard});

  final AdminUser initial;
  final VoidCallback onOpenCard;

  @override
  State<_UserSheet> createState() => _UserSheetState();
}

class _UserSheetState extends State<_UserSheet> {
  late AdminUser _user = widget.initial;
  String? _error;

  AdminUsersCubit get _cubit => context.read();

  Future<void> _run(Future<String?> change) async {
    setState(() => _error = null);
    final error = await change;
    if (mounted) setState(() => _error = error);
  }

  void _refuse(String problem) => setState(() => _error = problem);

  Future<void> _pickRole() async {
    final cubit = _cubit;
    final user = _user;
    final role = await showAppActionSheet<String>(
      context: context,
      icon: Icons.badge_outlined,
      caption: user.title,
      title: 'Роль в системе',
      actions: [
        for (final role in assignableRoles(cubit.access, cubit.state.summary))
          AppSheetActionItem(
            value: role,
            icon: roleIcon(role),
            label: role,
            selected: role == user.role,
          ),
      ],
    );
    if (role == null || role == user.role || !mounted) return;
    final problem = roleChangeProblem(cubit.access, user, role);
    if (problem != null) return _refuse(problem);
    final confirmed = await _confirm(
      title: 'Смена роли',
      before: user.role.isEmpty ? 'Не назначена' : user.role,
      after: role,
      beforeColor: roleColor(user.role),
      afterColor: roleColor(role),
      warning: roleChangeWarning(cubit.access, user, role),
    );
    if (confirmed) await _run(cubit.setRole(user, role));
  }

  Future<void> _pickTtRole() async {
    final cubit = _cubit;
    final user = _user;
    final role = await showAppActionSheet<TimeTrackingRole>(
      context: context,
      icon: Icons.timer_outlined,
      caption: user.title,
      title: 'Роль в учёте времени',
      actions: [
        for (final role in TimeTrackingRole.values)
          AppSheetActionItem(
            value: role,
            icon: role.icon,
            label: role.label,
            selected: role == user.ttRole,
          ),
      ],
    );
    if (role == null || role == user.ttRole || !mounted) return;
    final problem = ttRoleChangeProblem(user, role);
    if (problem != null) return _refuse(problem);
    final confirmed = await _confirm(
      title: 'Смена роли в учёте времени',
      before: user.ttRole.label,
      after: role.label,
      beforeColor: user.ttRole.color,
      afterColor: role.color,
    );
    if (confirmed) await _run(cubit.setTimeTrackingRole(user, role));
  }

  Future<void> _pickPosition() async {
    final cubit = _cubit;
    final user = _user;
    final current = user.position ?? '';
    final positions = cubit.state.positions;
    final position = await showAppSearchSheet<String>(
      context: context,
      title: 'Должность',
      subtitle: user.title,
      icon: Icons.work_outline_rounded,
      searchHint: 'Найти должность',
      emptyText: 'Такой должности нет',
      search: (query) => [
        if (query.trim().isEmpty) '',
        ...searchText(positions, query),
      ],
      itemBuilder: (_, item, onTap) {
        final selected = item.toLowerCase() == current.toLowerCase();
        return AppSheetAction(
          icon: item.isEmpty
              ? Icons.remove_circle_outline_rounded
              : Icons.work_outline_rounded,
          label: item.isEmpty ? 'Не указана' : item,
          selected: selected,
          trailing: selected ? null : const SizedBox.shrink(),
          onTap: onTap,
        );
      },
    );
    if (position == null || position == current || !mounted) return;
    await _run(cubit.setPosition(user, position.isEmpty ? null : position));
  }

  Future<void> _toggleBlocked() async {
    final user = _user;
    if (!user.blocked) {
      final confirmed = await showAppConfirmSheet(
        context: context,
        title: 'Заблокировать сотрудника?',
        message: '${user.title} не сможет войти в систему.',
        confirmLabel: 'Заблокировать',
        icon: Icons.lock_outline_rounded,
        danger: true,
      );
      if (!confirmed || !mounted) return;
    }
    await _run(_cubit.setBlocked(user, !user.blocked));
  }

  Future<void> _toggleArchived() async {
    final user = _user;
    if (!user.archived) {
      final confirmed = await showAppConfirmSheet(
        context: context,
        title: 'Перенести в архив?',
        message:
            '${user.title} пропадёт из списков. Вернуть из архива можно в '
            'любой момент.',
        confirmLabel: 'В архив',
        icon: Icons.archive_outlined,
        danger: true,
      );
      if (!confirmed || !mounted) return;
    }
    await _run(_cubit.setArchived(user, !user.archived));
  }

  Future<bool> _confirm({
    required String title,
    required String before,
    required String after,
    required Color beforeColor,
    required Color afterColor,
    String? warning,
  }) async =>
      await showAppSheet<bool>(
        context: context,
        builder: (sheetContext) => AppSheetLayout(
          bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          header: AppSheetHeader(
            leading: AdminAvatar(user: _user, size: 40),
            title: title,
            subtitle: _user.title,
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ChangeRow(label: 'Было', value: before, color: beforeColor),
              const SizedBox(height: 8),
              _ChangeRow(label: 'Будет', value: after, color: afterColor),
              if (warning != null) ...[
                const SizedBox(height: 12),
                _Warning(warning),
              ],
            ],
          ),
          footer: AppSheetFooterButtons(
            primaryLabel: 'Сменить',
            onPrimary: () => Navigator.pop(sheetContext, true),
          ),
        ),
      ) ??
      false;

  void _follow(BuildContext context, AdminUsersState state) {
    final fresh = state.userById(_user.id);
    if (fresh != null) {
      setState(() => _user = fresh);
    } else if (!state.loading && state.error == null) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<AdminUsersCubit, AdminUsersState>(
        listenWhen: (before, after) => before.users != after.users,
        listener: _follow,
        builder: (context, state) {
          final user = _user;
          final busy = state.busy.contains(user.id) || state.loading;
          final locked = userChangeProblem(_cubit.access, user);
          final enabled = !busy && locked == null;
          return AppSheetLayout(
            header: AppSheetHeader(
              leading: AdminAvatar(user: user, size: 44),
              title: user.title,
              subtitle: user.email,
              trailing: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: AppSpinner(strokeWidth: 2),
                    )
                  : null,
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) AppErrorBanner(_error!),
                if (locked != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppHint(locked),
                  ),
                AppSheetAction(
                  icon: roleIcon(user.role),
                  label: 'Роль',
                  hint: user.role.isEmpty ? 'Не назначена' : user.role,
                  enabled: enabled,
                  onTap: _pickRole,
                ),
                AppSheetAction(
                  icon: user.ttRole.icon,
                  label: 'Учёт времени',
                  hint: user.ttRole.label,
                  enabled: enabled,
                  onTap: _pickTtRole,
                ),
                AppSheetAction(
                  icon: Icons.work_outline_rounded,
                  label: 'Должность',
                  hint: user.position ?? 'Не указана',
                  enabled: enabled,
                  onTap: _pickPosition,
                ),
                const AppSheetDivider(),
                AppSheetAction(
                  icon: Icons.assignment_ind_outlined,
                  label: 'Карточка сотрудника',
                  hint: 'Ставки, проекты, нагрузка',
                  onTap: widget.onOpenCard,
                ),
                if (user.email.isNotEmpty)
                  AppSheetAction(
                    icon: Icons.mail_outline_rounded,
                    label: 'Написать письмо',
                    hint: user.email,
                    onTap: () => writeMail(context, user.email),
                  ),
                const AppSheetDivider(),
                AppSheetAction(
                  icon: user.blocked
                      ? Icons.lock_open_rounded
                      : Icons.lock_outline_rounded,
                  label: user.blocked ? 'Разблокировать' : 'Заблокировать',
                  enabled: enabled,
                  danger: !user.blocked,
                  trailing: const SizedBox.shrink(),
                  onTap: _toggleBlocked,
                ),
                AppSheetAction(
                  icon: user.archived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                  label: user.archived ? 'Вернуть из архива' : 'В архив',
                  enabled: enabled,
                  danger: !user.archived,
                  trailing: const SizedBox.shrink(),
                  onTap: _toggleArchived,
                ),
              ],
            ),
            footer: const AppSheetCancelButton(label: 'Закрыть'),
          );
        },
      );
}

class _ChangeRow extends StatelessWidget {
  const _ChangeRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 56, child: Text(label, style: adminNoteStyle(context))),
      Flexible(
        child: AppTag(label: value, color: color, dot: true),
      ),
    ],
  );
}

class _Warning extends StatelessWidget {
  const _Warning(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: adminWarning.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIcon(
          Icons.warning_amber_rounded,
          size: 19,
          color: context.readableInk(adminWarning),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: adminNoteStyle(
              context,
            ).copyWith(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      ],
    ),
  );
}
