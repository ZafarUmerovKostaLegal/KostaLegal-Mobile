import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/security_logic.dart';
import '../../domain/security_models.dart';
import '../security_ui.dart';

typedef UserChoice = ({GuardUser? user});

Future<UserChoice?> pickGuardUser(
  BuildContext context,
  List<GuardUser> users, {
  required GuardUser? current,
  String all = 'Все пользователи',
  String? Function(GuardUser? user)? hint,
}) => showAppActionSheet<UserChoice>(
  context: context,
  title: 'Пользователь',
  caption: 'Компьютеры на контроле',
  icon: Icons.computer_rounded,
  actions: [
    for (final user in <GuardUser?>[null, ...users])
      AppSheetActionItem(
        value: (user: user),
        icon: user == null
            ? Icons.groups_outlined
            : Icons.person_outline_rounded,
        label: user?.login ?? all,
        hint: hint?.call(user) ?? user?.host,
        selected: user == current,
      ),
  ],
);

Future<GuardFilter?> showSecurityFilterSheet(
  BuildContext context,
  GuardFilter filter,
  List<GuardUser> users, {
  required bool channels,
}) => showAppSheet<GuardFilter>(
  context: context,
  builder: (_) =>
      _FilterSheet(filter: filter, users: users, channels: channels),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.filter,
    required this.users,
    required this.channels,
  });

  final GuardFilter filter;
  final List<GuardUser> users;
  final bool channels;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late GuardUser? _user = guardUser(widget.users, widget.filter.userId);
  late GuardChannel? _channel = widget.filter.channel;

  Future<void> _pickUser() async {
    final choice = await pickGuardUser(context, widget.users, current: _user);
    if (choice != null && mounted) setState(() => _user = choice.user);
  }

  Future<void> _pickChannel() async {
    final choice = await showAppActionSheet<({GuardChannel? channel})>(
      context: context,
      title: 'Канал',
      caption: 'Как пытались передать файл',
      icon: Icons.filter_list_rounded,
      actions: [
        for (final channel in [null, ...GuardChannel.values])
          AppSheetActionItem(
            value: (channel: channel),
            icon: channel?.icon ?? Icons.all_inclusive_rounded,
            label: channel?.label ?? 'Все каналы',
            selected: channel == _channel,
          ),
      ],
    );
    if (choice != null && mounted) setState(() => _channel = choice.channel);
  }

  void _close(GuardUser? user, GuardChannel? channel) => Navigator.pop(
    context,
    GuardFilter(
      query: widget.filter.query,
      status: widget.filter.status,
      userId: user?.id,
      channel: channel,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return AppSheetLayout(
      header: const AppSheetHeader(
        icon: Icons.tune_rounded,
        title: 'Фильтр журнала',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppLabeledField(
            label: 'Пользователь',
            child: AppPickerField(
              value: user == null ? null : userLine(user),
              placeholder: 'Все пользователи',
              onTap: _pickUser,
              onClear: user == null ? null : () => setState(() => _user = null),
            ),
          ),
          if (widget.channels) ...[
            const SizedBox(height: 14),
            AppLabeledField(
              label: 'Канал',
              child: AppPickerField(
                value: _channel?.label,
                placeholder: 'Все каналы',
                onTap: _pickChannel,
                onClear: _channel == null
                    ? null
                    : () => setState(() => _channel = null),
              ),
            ),
          ],
        ],
      ),
      footer: AppSheetFooterButtons(
        secondaryLabel: 'Сбросить',
        onSecondary: () => _close(null, null),
        primaryLabel: 'Показать',
        onPrimary: () => _close(_user, _channel),
      ),
    );
  }
}
