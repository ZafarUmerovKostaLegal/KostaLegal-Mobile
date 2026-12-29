import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/widgets/app_controls.dart';

import '../../state/chats_cubit.dart';
import '../../widgets/adaptive_panel.dart';
import '../../widgets/avatar.dart';
import '../../widgets/section_card.dart';

Future<void> showNewChat(BuildContext context, {required bool channel}) {
  return showAdaptivePanel<void>(
    context,
    builder: (_) => NewChatPanel(channel: channel),
  );
}

class NewChatPanel extends StatefulWidget {
  const NewChatPanel({super.key, required this.channel});

  final bool channel;

  @override
  State<NewChatPanel> createState() => _NewChatPanelState();
}

class _NewChatPanelState extends State<NewChatPanel> {
  final TextEditingController _title = TextEditingController();
  final Set<String> _members = {};

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _create() {
    final cubit = context.read<ChatsCubit>();
    final title = _title.text.trim();
    if (title.isEmpty) return;
    if (widget.channel) {
      cubit.createChannel(title: title, memberIds: _members.toList());
    } else {
      cubit.createGroup(title: title, memberIds: _members.toList());
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final contacts = context.read<ChatsCubit>().state.contacts;
    final name = _title.text.trim();

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        titleSpacing: 0,
        title: Text(widget.channel ? 'Новый канал' : 'Новая группа'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: name.isEmpty ? null : _create,
              child: const Text('Создать'),
            ),
          ),
        ],
      ),
      body: ListView(
        primary: false,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(
              children: [
                Avatar(
                  label: name.isEmpty ? '+' : name,
                  color: scheme.primary,
                  size: 72,
                  icon: name.isEmpty
                      ? (widget.channel
                            ? Icons.campaign_outlined
                            : Icons.group_outlined)
                      : null,
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: TextField(
                    controller: _title,
                    autofocus: true,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    decoration: appInputDecoration(
                      context,
                      widget.channel ? 'Название канала' : 'Название группы',
                    ),
                  ),
                ),
              ],
            ),
          ),
          SectionCard(
            title:
                '${widget.channel ? 'Подписчики' : 'Участники'} · '
                '${_members.length}',
            children: [
              for (final user in contacts)
                CheckboxListTile.adaptive(
                  value: _members.contains(user.id),
                  secondary: Avatar.user(user, size: 42),
                  title: Text(user.name),
                  subtitle: user.role.isEmpty ? null : Text(user.role),
                  onChanged: (v) => setState(() {
                    if (v ?? false) {
                      _members.add(user.id);
                    } else {
                      _members.remove(user.id);
                    }
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
