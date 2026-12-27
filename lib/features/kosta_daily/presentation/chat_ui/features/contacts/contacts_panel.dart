import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../core/router/app_router.dart';
import '../../state/chats_cubit.dart';
import '../../widgets/adaptive_panel.dart';
import '../../widgets/avatar.dart';

Future<void> showContacts(BuildContext context) async {
  final router = GoRouter.of(context);
  final chatId = await showAdaptivePanel<String>(
    context,
    builder: (_) => const ContactsPanel(),
  );
  if (chatId != null) router.go(Routes.chat(chatId));
}

class ContactsPanel extends StatefulWidget {
  const ContactsPanel({super.key});

  @override
  State<ContactsPanel> createState() => _ContactsPanelState();
}

class _ContactsPanelState extends State<ContactsPanel> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cubit = context.read<ChatsCubit>();
    final contacts = [
      for (final u in cubit.state.contacts)
        if (_query.isEmpty ||
            u.name.toLowerCase().contains(_query.toLowerCase()) ||
            u.email.toLowerCase().contains(_query.toLowerCase()))
          u,
    ];

    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        titleSpacing: 0,
        title: const Text(
          'Контакты',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              height: 42,
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _query = v.trim()),
                style: const TextStyle(fontSize: 15.5),
                decoration: InputDecoration(
                  hintText: 'Поиск',
                  filled: true,
                  fillColor: scheme.surfaceContainerHighest,
                  contentPadding: EdgeInsets.zero,
                  prefixIcon: const AppIcon(Icons.search, size: 21),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(21),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              primary: false,
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: contacts.length,
              itemBuilder: (context, i) {
                final user = contacts[i];
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 2,
                  ),
                  horizontalTitleGap: 14,
                  leading: Avatar.user(user, size: 48),
                  title: Text(
                    user.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    user.online
                        ? 'в сети'
                        : [
                            user.role,
                            user.email,
                          ].where((t) => t.isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: user.online
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () =>
                      Navigator.pop(context, cubit.openDirect(user.id)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
