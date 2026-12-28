import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/widgets/app_controls.dart';
import '../../models/models.dart';
import '../../state/chats_cubit.dart';
import '../../widgets/adaptive_panel.dart';
import '../../widgets/avatar.dart';

Future<void> showAddMembers(BuildContext context, Chat chat) =>
    showAdaptivePanel<void>(context, builder: (_) => AddMembersPanel(chat));

class AddMembersPanel extends StatefulWidget {
  const AddMembersPanel(this.chat, {super.key});

  final Chat chat;

  @override
  State<AddMembersPanel> createState() => _AddMembersPanelState();
}

class _AddMembersPanelState extends State<AddMembersPanel> {
  final _search = TextEditingController();
  final _selected = <String>{};
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final problem = await context.read<ChatsCubit>().addMembers(
      widget.chat.id,
      _selected.toList(),
    );
    if (!mounted) return;
    if (problem == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = false;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final candidates = [
      for (final user in context.read<ChatsCubit>().state.contacts)
        if (!widget.chat.memberIds.contains(user.id) &&
            ('${user.name} ${user.email}'.toLowerCase().contains(query)))
          user,
    ];
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: const Text(
          'Добавить участников',
          style: TextStyle(fontSize: 17),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: AppSearchField(
              controller: _search,
              hint: 'Поиск сотрудников',
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: candidates.isEmpty
                ? Center(
                    child: Text(
                      query.isEmpty
                          ? 'Все сотрудники уже в чате'
                          : 'Никого не найдено',
                    ),
                  )
                : ListView.builder(
                    primary: false,
                    itemCount: candidates.length,
                    itemBuilder: (context, i) {
                      final user = candidates[i];
                      return CheckboxListTile.adaptive(
                        value: _selected.contains(user.id),
                        secondary: Avatar.user(user, size: 40),
                        title: Text(user.name),
                        subtitle: user.email.isEmpty ? null : Text(user.email),
                        onChanged: (value) => setState(
                          () => value ?? false
                              ? _selected.add(user.id)
                              : _selected.remove(user.id),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppHint(_problem!, error: true),
              ),
            FilledButton(
              onPressed: _busy || _selected.isEmpty ? null : _add,
              child: Text(
                _busy
                    ? 'Добавление…'
                    : _selected.isEmpty
                    ? 'Добавить'
                    : 'Добавить (${_selected.length})',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
