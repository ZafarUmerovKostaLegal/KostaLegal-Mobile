import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_ui.dart';

Future<void> showTodoInvites(BuildContext context) =>
    showTodoSheet<void>(context, const TodoInvitesSheet());

Future<void> showTodoMembers(BuildContext context) =>
    showTodoSheet<void>(context, const TodoMembersSheet());

class TodoInvitesSheet extends StatefulWidget {
  const TodoInvitesSheet({super.key});

  @override
  State<TodoInvitesSheet> createState() => _TodoInvitesSheetState();
}

class _TodoInvitesSheetState extends State<TodoInvitesSheet> {
  int? _busy;
  String? _error;

  Future<void> _answer(TodoInvite invite, {required bool accept}) async {
    setState(() {
      _busy = invite.id;
      _error = null;
    });
    final cubit = context.todo;
    final error = accept
        ? await cubit.acceptInvite(invite)
        : await cubit.declineInvite(invite);
    if (!mounted) return;
    if (accept && error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = null;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<TodoCubit, TodoState>(
    builder: (context, state) => AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.mail_outline_rounded,
        caption: 'Список дел',
        title: 'Приглашения на доски',
        onClose: () => Navigator.of(context).pop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            TodoHint(_error!, error: true),
            const SizedBox(height: 10),
          ],
          if (state.invites.isEmpty)
            const TodoEmpty(
              icon: Icons.mark_email_read_outlined,
              title: 'Нет ожидающих приглашений',
            ),
          for (final invite in state.invites)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invite.boardTitle.trim().isEmpty
                          ? 'Доска ${invite.boardId}'
                          : invite.boardTitle,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: context.todoScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    TodoHint('Роль: ${todoRoleLabel(invite.role)}'),
                    const SizedBox(height: 12),
                    AppSheetFooterButtons(
                      primaryLabel: 'Принять',
                      secondaryLabel: 'Отклонить',
                      busy: _busy == invite.id,
                      onPrimary: _busy == null
                          ? () => _answer(invite, accept: true)
                          : null,
                      onSecondary: _busy == null
                          ? () => _answer(invite, accept: false)
                          : () {},
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class TodoMembersSheet extends StatefulWidget {
  const TodoMembersSheet({super.key});

  @override
  State<TodoMembersSheet> createState() => _TodoMembersSheetState();
}

class _TodoMembersSheetState extends State<TodoMembersSheet> {
  List<TodoMember>? _members;
  final _selected = <int>{};
  String _role = 'editor';
  bool _instant = true;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run(context.todo.members);
  }

  Future<bool> _run(Future<List<TodoMember>> Function() request) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final members = await request();
      if (mounted) setState(() => _members = members);
      return true;
    } catch (e) {
      if (mounted) setState(() => _error = userErrorText(e));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final ok = await _run(
      () => context.todo.addMembers(
        userIds: _selected.toList(),
        role: _role,
        instant: _instant,
      ),
    );
    if (!ok || !mounted) return;
    setState(_selected.clear);
    if (!_instant) context.todoMessage('Приглашения отправлены');
  }

  Future<void> _manage(TodoMember member) async {
    final cubit = context.todo;
    final person = cubit.state.person(member.userId);
    final action = await showAppActionSheet<String>(
      context: context,
      caption: 'Участник доски',
      title: person.label,
      icon: Icons.person_outline_rounded,
      actions: [
        for (final role in const ['editor', 'viewer'])
          AppSheetActionItem(
            value: role,
            icon: role == 'editor'
                ? Icons.edit_outlined
                : Icons.visibility_outlined,
            label: todoRoleLabel(role),
            selected: member.role == role,
          ),
        const AppSheetActionItem(
          value: 'remove',
          icon: Icons.person_remove_outlined,
          label: 'Исключить',
          danger: true,
          separated: true,
        ),
      ],
    );
    if (action == null || action == member.role || !mounted) return;
    if (action != 'remove') {
      await _run(() => cubit.setMemberRole(member.userId, action));
      return;
    }
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Исключить участника?',
      message: '${person.label} больше не увидит эту доску.',
      confirmLabel: 'Исключить',
      icon: Icons.person_remove_outlined,
      danger: true,
    );
    if (ok && mounted) await _run(() => cubit.removeMember(member.userId));
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<TodoCubit, TodoState>(
    builder: (context, state) {
      final members = _members;
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.group_outlined,
          caption: state.board?.title,
          title: 'Участники доски',
          onClose: () => Navigator.of(context).pop(),
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 3,
              child: _busy ? const LinearProgressIndicator() : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              TodoHint(_error!, error: true),
            ],
            if (members == null && !_busy)
              TextButton(
                onPressed: () => _run(context.todo.members),
                child: const Text('Повторить'),
              ),
            for (final m in members ?? const <TodoMember>[])
              TodoPersonTile(
                person: state.person(m.userId),
                onTap: m.isOwner || _busy ? null : () => _manage(m),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TodoHint(todoRoleLabel(m.role)),
                    if (!m.isOwner)
                      const AppIcon(Icons.expand_more_rounded, size: 18),
                  ],
                ),
              ),
            if (members != null) ...[
              TodoSectionTitle(
                'Добавить участников',
                trailing: _selected.isEmpty
                    ? null
                    : TodoHint('Выбрано: ${_selected.length}'),
              ),
              TodoPeoplePicker(
                selected: _selected,
                exclude: {for (final m in members) m.userId},
                onToggle: (id) => setState(() {
                  if (!_selected.remove(id)) _selected.add(id);
                }),
              ),
              const SizedBox(height: 12),
              const TodoHint('Роль новых участников'),
              const SizedBox(height: 6),
              AppSegmentedControl<String>(
                segments: const [
                  ButtonSegment(value: 'editor', label: Text('Редактор')),
                  ButtonSegment(value: 'viewer', label: Text('Просмотр')),
                ],
                selected: {_role},
                onSelectionChanged: (v) => setState(() => _role = v.first),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _instant,
                onChanged: (v) => setState(() => _instant = v),
                title: const Text(
                  'Добавить сразу',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
        footer: AppSheetFooterButtons(
          primaryLabel: 'Добавить',
          secondaryLabel: 'Закрыть',
          busy: _busy && members != null,
          onPrimary: _selected.isEmpty ? null : _add,
        ),
      );
    },
  );
}
