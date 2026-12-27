import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/user_card_cubit.dart';
import 'admin_user_tile.dart';

class UserBasicTab extends StatelessWidget {
  const UserBasicTab({super.key});

  Future<void> _editInitials(BuildContext context, AdminUser user) =>
      _showValueSheet(
        context,
        icon: Icons.text_fields_rounded,
        title: 'Инициалы',
        subtitle: user.title,
        label: 'От 3 до 8 букв',
        hint: 'Например, ZUM',
        initial: user.initials,
        note: 'Пустое поле вернёт инициалы из имени.',
        prepare: normalizeInitials,
        check: initialsProblem,
        save: context.read<UserCardCubit>().saveInitials,
      );

  Future<void> _editCapacity(BuildContext context, AdminUser user) async {
    final cubit = context.read<UserCardCubit>();
    final current = user.weeklyCapacity;
    final picked = await showAppActionSheet<int>(
      context: context,
      icon: Icons.hourglass_bottom_rounded,
      caption: user.title,
      title: 'Нагрузка в неделю',
      actions: [
        for (final hours in capacityOptions)
          AppSheetActionItem(
            value: hours,
            icon: Icons.schedule_rounded,
            label: '$hours часов',
            hint: hours == defaultWeeklyCapacity ? 'По умолчанию' : null,
            selected: current == hours,
          ),
        AppSheetActionItem(
          value: 0,
          icon: Icons.edit_outlined,
          label: 'Своё значение',
          separated: true,
          selected: current != null && !capacityOptions.contains(current),
        ),
      ],
    );
    if (picked == null || !context.mounted) return;
    if (picked > 0) {
      final error = await cubit.saveCapacity(picked.toDouble());
      if (context.mounted) {
        context.showAppMessage(error ?? 'Нагрузка сохранена');
      }
      return;
    }
    await _showValueSheet(
      context,
      icon: Icons.hourglass_bottom_rounded,
      title: 'Нагрузка в неделю',
      subtitle: user.title,
      label: 'Часов в неделю',
      hint: 'От 1 до 168',
      initial: current == null ? '' : formatNumber(current),
      keyboard: const TextInputType.numberWithOptions(decimal: true),
      check: (text) =>
          parseCapacity(text) == null ? 'Введите число от 1 до 168' : null,
      save: (text) => cubit.saveCapacity(parseCapacity(text)!),
    );
  }

  Future<void> _toggleArchived(BuildContext context, AdminUser user) async {
    final cubit = context.read<UserCardCubit>();
    if (!user.archived) {
      final confirmed = await showAppConfirmSheet(
        context: context,
        title: 'Перенести в архив?',
        message: '${user.title} пропадёт из списков учёта времени.',
        confirmLabel: 'В архив',
        icon: Icons.archive_outlined,
        danger: true,
      );
      if (!confirmed) return;
    }
    final error = await cubit.setManualArchived(!user.archived);
    if (context.mounted) {
      context.showAppMessage(
        error ?? (user.archived ? 'Возвращён из архива' : 'Перенесён в архив'),
      );
    }
  }

  String _date(DateTime? date) =>
      date == null ? '—' : DateFormat('dd.MM.yyyy').format(date.toLocal());

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<UserCardCubit, UserCardState>(
        builder: (context, state) {
          final user = state.user!;
          final gutter = PageInsets.gutterOf(context);
          final capacity = user.weeklyCapacity;
          return ListView(
            padding: EdgeInsets.fromLTRB(
              gutter,
              0,
              gutter,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              _Profile(user: user),
              const SizedBox(height: 10),
              _Rows([
                _Row(
                  icon: Icons.hourglass_bottom_rounded,
                  label: 'Нагрузка',
                  value: capacity == null
                      ? '${formatNumber(defaultWeeklyCapacity)} ч в неделю, '
                            'по умолчанию'
                      : '${formatNumber(capacity)} ч в неделю',
                  onTap: () => _editCapacity(context, user),
                ),
                if (!user.manual)
                  _Row(
                    icon: Icons.text_fields_rounded,
                    label: 'Инициалы',
                    value: user.initials.isEmpty
                        ? '${userInitials(user)}, из имени'
                        : user.initials,
                    onTap: () => _editInitials(context, user),
                  ),
                if (user.email.isNotEmpty)
                  _Row(
                    icon: Icons.mail_outline_rounded,
                    label: 'Почта',
                    value: user.email,
                    trailing: Icons.arrow_outward_rounded,
                    onTap: () => writeMail(context, user.email),
                  ),
              ]),
              const SizedBox(height: 10),
              _Rows([
                _Row(icon: Icons.tag_rounded, label: 'ID', value: '${user.id}'),
                _Row(
                  icon: Icons.event_available_outlined,
                  label: 'Создан',
                  value: _date(user.createdAt),
                ),
                if (user.updatedAt != null)
                  _Row(
                    icon: Icons.update_rounded,
                    label: 'Обновлён',
                    value: _date(user.updatedAt),
                  ),
              ]),
              const SizedBox(height: 12),
              AppHint(
                user.manual
                    ? 'Сотрудник заведён в учёте времени вручную, без '
                          'учётной записи Microsoft.'
                    : 'Имя и почта приходят из учётной записи Microsoft.',
              ),
              if (user.manual) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _toggleArchived(context, user),
                  style: appButtonStyle,
                  icon: AppIcon(
                    user.archived
                        ? Icons.unarchive_outlined
                        : Icons.archive_outlined,
                    size: 19,
                  ),
                  label: Text(user.archived ? 'Вернуть из архива' : 'В архив'),
                ),
              ],
            ],
          );
        },
      );
}

class _Profile extends StatelessWidget {
  const _Profile({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) => AdminCard(
    child: Row(
      children: [
        AdminAvatar(user: user, size: 56),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: adminTitleStyle(context).copyWith(fontSize: 16),
              ),
              const SizedBox(height: 1),
              Text(
                user.position ?? 'Должность не указана',
                style: adminNoteStyle(context),
              ),
              const SizedBox(height: 7),
              AdminUserTags(user: user),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => AdminCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0)
            Divider(
              height: 1,
              indent: 46,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          row,
        ],
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing = Icons.edit_outlined,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final IconData trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              AppIcon(icon, size: 19, color: scheme.onSurfaceVariant),
              const SizedBox(width: 13),
              Text(label, style: adminNoteStyle(context)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: adminTitleStyle(context).copyWith(fontSize: 14),
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 10),
                AppIcon(trailing, size: 17, color: scheme.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showValueSheet(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String subtitle,
  required String label,
  required String hint,
  required String initial,
  required String? Function(String text) check,
  required Future<String?> Function(String text) save,
  String Function(String text)? prepare,
  TextInputType? keyboard,
  String? note,
}) async {
  final saved = await showAppSheet<bool>(
    context: context,
    builder: (_) => _ValueSheet(
      icon: icon,
      title: title,
      subtitle: subtitle,
      label: label,
      hint: hint,
      initial: initial,
      check: check,
      save: save,
      prepare: prepare,
      keyboard: keyboard,
      note: note,
    ),
  );
  if (saved == true && context.mounted) context.showAppMessage('Сохранено');
}

class _ValueSheet extends StatefulWidget {
  const _ValueSheet({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.label,
    required this.hint,
    required this.initial,
    required this.check,
    required this.save,
    required this.prepare,
    required this.keyboard,
    required this.note,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String label;
  final String hint;
  final String initial;
  final String? Function(String text) check;
  final Future<String?> Function(String text) save;
  final String Function(String text)? prepare;
  final TextInputType? keyboard;
  final String? note;

  @override
  State<_ValueSheet> createState() => _ValueSheetState();
}

class _ValueSheetState extends State<_ValueSheet> {
  late final _text = TextEditingController(text: widget.initial);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final prepare = widget.prepare;
    final text = prepare == null ? _text.text.trim() : prepare(_text.text);
    final problem = widget.check(text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.save(text);
    if (!mounted) return;
    if (error == null) {
      HapticFeedback.selectionClick();
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
    header: AppSheetHeader(
      icon: widget.icon,
      title: widget.title,
      subtitle: widget.subtitle,
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) AppErrorBanner(_error!),
        AppLabeledField(
          label: widget.label,
          child: AppTextField(
            controller: _text,
            hint: widget.hint,
            keyboard: widget.keyboard,
            capitalize: false,
            maxLength: 8,
          ),
        ),
        if (widget.note != null) AppHint(widget.note!),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Сохранить',
      onPrimary: _save,
      busy: _busy,
    ),
  );
}
