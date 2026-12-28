import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/widgets/app_sheet.dart';
import '../../../domain/chat_ui_helpers.dart';
import '../models/models.dart';
import '../state/chats_cubit.dart';

const _unmute = -1;

Future<void> showMuteOptions(BuildContext context, Chat chat) async {
  final cubit = context.read<ChatsCubit>();
  final choice = await showAppActionSheet<int>(
    context: context,
    icon: chat.muted
        ? Icons.notifications_off_outlined
        : Icons.notifications_outlined,
    caption: chat.title,
    title: chat.muted ? 'Уведомления выключены' : 'Уведомления включены',
    subtitle: chat.muted
        ? muteLabel(chat.room?.mutedUntil)
        : 'Отключить для этого чата',
    actions: [
      if (chat.muted)
        const AppSheetActionItem(
          value: _unmute,
          icon: Icons.notifications_outlined,
          label: 'Включить уведомления',
        ),
      for (final (minutes, label) in muteOptions)
        AppSheetActionItem(
          value: minutes,
          icon: Icons.notifications_off_outlined,
          label: label,
        ),
    ],
  );
  if (choice != null) cubit.mute(chat.id, choice == _unmute ? null : choice);
}
