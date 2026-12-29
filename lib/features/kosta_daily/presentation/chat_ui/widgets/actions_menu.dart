import 'package:flutter/material.dart';

import '../../../../../core/widgets/app_icon.dart';
import '../../../../../core/widgets/app_sheet.dart';
import '../core/adaptive.dart';

class MenuAction {
  const MenuAction(
    this.value,
    this.label,
    this.icon, {
    this.destructive = false,
  });

  final String value;
  final String label;
  final IconData icon;
  final bool destructive;
}

const String kReactionPrefix = 'react:';

Future<String?> showActionsMenu(
  BuildContext context, {
  required Offset position,
  required List<MenuAction> actions,
  List<String> reactions = const [],
  String title = 'Сообщение',
}) {
  final scheme = Theme.of(context).colorScheme;

  if (Adaptive.isDesktop) {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;

    final local = overlay.globalToLocal(position);
    return showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        local & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: <PopupMenuEntry<String>>[
        if (reactions.isNotEmpty) _ReactionsEntry(reactions),
        if (reactions.isNotEmpty) const PopupMenuDivider(height: 8),
        for (final a in actions)
          PopupMenuItem<String>(
            value: a.value,
            height: 44,
            child: Row(
              children: [
                AppIcon(
                  a.icon,
                  size: 21,
                  color: a.destructive ? scheme.error : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 14),
                Flexible(
                  child: Text(
                    a.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      color: a.destructive ? scheme.error : scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  return showAppActionSheet<String>(
    context: context,
    icon: Icons.chat_bubble_outline_rounded,
    caption: 'Действия',
    title: title,
    top: reactions.isEmpty
        ? null
        : Builder(
            builder: (sheetContext) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final e in reactions)
                    _ReactionButton(
                      emoji: e,
                      size: 30,
                      onTap: () =>
                          Navigator.pop(sheetContext, '$kReactionPrefix$e'),
                    ),
                ],
              ),
            ),
          ),
    actions: [
      for (final a in actions)
        AppSheetActionItem(
          value: a.value,
          icon: a.icon,
          label: a.label,
          danger: a.destructive,
          separated: a.destructive,
        ),
    ],
  );
}

class _ReactionButton extends StatelessWidget {
  const _ReactionButton({
    required this.emoji,
    required this.onTap,
    this.size = 22,
  });

  final String emoji;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Text(emoji, style: TextStyle(fontSize: size, height: 1.15)),
      ),
    );
  }
}

class _ReactionsEntry extends PopupMenuEntry<String> {
  const _ReactionsEntry(this.reactions);

  final List<String> reactions;

  @override
  double get height => 44;

  @override
  bool represents(String? value) => false;

  @override
  State<_ReactionsEntry> createState() => _ReactionsEntryState();
}

class _ReactionsEntryState extends State<_ReactionsEntry> {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in widget.reactions)
            _ReactionButton(
              emoji: e,
              onTap: () => Navigator.pop<String>(context, '$kReactionPrefix$e'),
            ),
        ],
      ),
    );
  }
}
