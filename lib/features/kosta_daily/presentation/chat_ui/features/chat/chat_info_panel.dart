import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/widgets/adaptive_controls.dart';
import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/chat_ui_helpers.dart';
import '../../core/router/app_router.dart';
import '../../models/models.dart';
import '../../state/chats_cubit.dart';
import '../../widgets/adaptive_panel.dart';
import '../../widgets/avatar.dart';
import '../../widgets/mute_sheet.dart';
import '../../widgets/section_card.dart';
import 'add_members_panel.dart';

Future<void> showChatInfo(BuildContext context, String chatId) {
  context.read<ChatsCubit>().loadMembers();
  return showAdaptivePanel<void>(
    context,
    builder: (_) => ChatInfoPanel(chatId: chatId),
  );
}

Future<bool> confirmDeleteGroup(BuildContext context, Chat chat) =>
    confirmAction(
      context,
      title: 'Удалить группу?',
      message:
          'Группа «${chat.title}» и её сообщения будут удалены для всех '
          'участников.',
      confirmLabel: 'Удалить',
    );

class ChatInfoPanel extends StatelessWidget {
  const ChatInfoPanel({super.key, required this.chatId});

  final String chatId;

  Future<void> _rename(BuildContext context, Chat chat) async {
    final cubit = context.read<ChatsCubit>();
    final value = await showTextPrompt(
      context,
      title: 'Название',
      initial: chat.title,
    );
    if (value != null) cubit.renameChat(chat.id, value);
  }

  Future<void> _exclude(BuildContext context, Chat chat, AppUser user) async {
    final cubit = context.read<ChatsCubit>();
    final ok = await confirmAction(
      context,
      title: 'Исключить участника?',
      message: '${user.name} больше не будет видеть сообщения этой группы.',
      confirmLabel: 'Исключить',
    );
    if (ok) cubit.removeMember(chat.id, user.id);
  }

  Future<void> _delete(BuildContext context, Chat chat) async {
    final cubit = context.read<ChatsCubit>();
    final router = GoRouter.of(context);
    final navigator = Navigator.of(context);
    final ok = await confirmDeleteGroup(context, chat);
    if (!ok) return;
    navigator.pop();
    router.go(Routes.chats);
    cubit.deleteChat(chat.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cubit = context.read<ChatsCubit>();

    return BlocBuilder<ChatsCubit, ChatsState>(
      builder: (context, state) {
        final chat = state.chatById(chatId);
        if (chat == null) {
          return const Scaffold(body: Center(child: Text('Чат удалён')));
        }
        final canEdit = chat.room?.canManageGroup ?? false;
        final isGroup = chat.type == ChatType.group;
        final isChannel = chat.type == ChatType.channel;
        final title = switch (chat.type) {
          ChatType.direct => 'Контакт',
          ChatType.group => 'Группа',
          ChatType.channel => 'Канал',
          ChatType.saved => 'Избранное',
        };

        return Scaffold(
          appBar: AppBar(
            title: Text(title, style: const TextStyle(fontSize: 17)),
            leading: const CloseButton(),
          ),
          body: ListView(
            primary: false,
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  children: [
                    Avatar.chat(chat, size: 88, showOnline: false),
                    const SizedBox(height: 14),
                    Text(
                      chat.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      chat.statusLine,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),

              if (canEdit)
                SectionCard(
                  title: 'Основное',
                  children: [
                    ListTile(
                      title: const Text('Название'),
                      subtitle: Text(chat.title),
                      trailing: const AppIcon(Icons.edit_outlined, size: 20),
                      onTap: () => _rename(context, chat),
                    ),
                  ],
                ),
              if (chat.room?.isCompanyChannel == true)
                SectionCard(
                  title: 'Описание',
                  children: [ListTile(title: Text(companyChannelHint))],
                ),

              SectionCard(
                title: 'Чат',
                children: [
                  SwitchListTile.adaptive(
                    title: const Text('Уведомления'),
                    value: !chat.muted,
                    subtitle: chat.muted
                        ? Text('Выключены ${muteLabel(chat.room?.mutedUntil)}')
                        : null,
                    onChanged: (_) => showMuteOptions(context, chat),
                  ),
                  if (chat.room?.isCompanyChannel != true)
                    SwitchListTile.adaptive(
                      title: const Text('Закрепить в списке'),
                      value: chat.pinned,
                      onChanged: (_) => cubit.togglePin(chat.id),
                    ),
                ],
              ),

              if (chat.type != ChatType.direct)
                SectionCard(
                  title: state.membersLoaded
                      ? '${isChannel ? 'Подписчики' : 'Участники'} · '
                            '${chat.memberIds.length + 1}'
                      : (isChannel ? 'Подписчики' : 'Участники'),
                  children: [
                    if (!state.membersLoaded)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(
                          child: SizedBox(
                            width: 22,
                            height: 22,
                            child: AppSpinner(strokeWidth: 2),
                          ),
                        ),
                      )
                    else ...[
                      ListTile(
                        leading: Avatar.user(state.me, size: 36),
                        title: const Text('Вы'),
                        trailing: state.adminIds.contains(kMeId)
                            ? const _AdminMark()
                            : null,
                      ),
                      for (final id in chat.memberIds)
                        if (state.user(id) case final user?)
                          ListTile(
                            leading: Avatar.user(user, size: 36),
                            title: Text(user.name),
                            subtitle: user.role.isEmpty
                                ? null
                                : Text(user.role),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (state.adminIds.contains(id))
                                  const _AdminMark(),
                                if (canEdit)
                                  IconButton(
                                    tooltip: 'Исключить',
                                    icon: const AppIcon(
                                      Icons.person_remove_outlined,
                                      size: 20,
                                    ),
                                    onPressed: () =>
                                        _exclude(context, chat, user),
                                  ),
                              ],
                            ),
                            onTap: isGroup || isChannel
                                ? () {
                                    final router = GoRouter.of(context);
                                    final navigator = Navigator.of(context);
                                    final direct = cubit.openDirect(user.id);
                                    navigator.pop();
                                    if (direct != null) {
                                      router.go(Routes.chat(direct));
                                    }
                                  }
                                : null,
                          ),
                      if (chat.room?.canManageMembers ?? false)
                        ListTile(
                          leading: AppIcon(
                            Icons.person_add_alt_1_outlined,
                            color: scheme.primary,
                          ),
                          title: Text(
                            'Добавить участников',
                            style: TextStyle(color: scheme.primary),
                          ),
                          onTap: () => showAddMembers(context, chat),
                        ),
                    ],
                  ],
                ),

              if (canEdit)
                SectionCard(
                  children: [
                    ListTile(
                      leading: AppIcon(
                        Icons.delete_outline,
                        color: scheme.error,
                      ),
                      title: Text(
                        'Удалить группу',
                        style: TextStyle(color: scheme.error),
                      ),
                      onTap: () => _delete(context, chat),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminMark extends StatelessWidget {
  const _AdminMark();

  @override
  Widget build(BuildContext context) => Text(
    'админ',
    style: TextStyle(
      fontSize: 13,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}
